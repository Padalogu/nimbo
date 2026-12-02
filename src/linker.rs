use std::fs;
use std::os::unix::fs::symlink;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

use crate::manifest::LinkSpec;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LinkOutcome {
    pub module: String,
    pub source: PathBuf,
    pub target: PathBuf,
    pub backup: Option<PathBuf>,
    pub status: String,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct UnlinkOutcome {
    pub module: String,
    pub target: PathBuf,
    pub link_dest: Option<PathBuf>,
    pub restored_backup: Option<PathBuf>,
    pub unlinked: bool,
    pub status: String,
}

struct PreparedLink {
    module: String,
    canonical_src: PathBuf,
    dst: PathBuf,
    already_linked: bool,
}

struct AppliedOp {
    dst: PathBuf,
    symlink_created: bool,
    backup_path: Option<PathBuf>,
    created_dirs: Vec<PathBuf>,
}

pub fn expand_home(raw: &str) -> PathBuf {
    if let Some(rest) = raw.strip_prefix("~/")
        && let Ok(home) = std::env::var("HOME")
    {
        return PathBuf::from(home).join(rest);
    }
    PathBuf::from(raw)
}

fn verify_parent_creatable(dst: &Path, module: &str) -> Result<(), String> {
    let Some(parent) = dst.parent() else {
        return Err(format!(
            "El destino para el módulo '{module}' no tiene directorio padre válido: {}",
            dst.display()
        ));
    };
    if parent.as_os_str().is_empty() {
        return Err(format!(
            "El destino para el módulo '{module}' requiere ruta con directorio padre explícito: {}",
            dst.display()
        ));
    }

    for anc in parent.ancestors() {
        if anc.as_os_str().is_empty() {
            break;
        }
        if let Ok(sr_meta) = fs::symlink_metadata(anc) {
            if !anc.is_dir() {
                return Err(format!(
                    "No se puede crear directorio padre para '{module}' ({}): '{}' existe y no es un directorio (tipo {:?})",
                    parent.display(),
                    anc.display(),
                    sr_meta.file_type()
                ));
            }
            return Ok(());
        }
    }

    Ok(())
}

fn rollback_ops(applied: Vec<AppliedOp>) {
    for op in applied.into_iter().rev() {
        if op.symlink_created {
            let _ = fs::remove_file(&op.dst);
        }
        if let Some(bak) = op.backup_path {
            let _ = fs::rename(&bak, &op.dst);
        }
        for dir in op.created_dirs.into_iter().rev() {
            let _ = fs::remove_dir(&dir);
        }
    }
}

fn create_dirs_tracked(parent: &Path) -> Result<Vec<PathBuf>, (Vec<PathBuf>, String)> {
    let mut missing: Vec<PathBuf> = parent
        .ancestors()
        .take_while(|p| !p.as_os_str().is_empty() && !p.exists())
        .map(Path::to_path_buf)
        .collect();
    missing.reverse();

    let mut created = Vec::new();
    for dir in missing {
        if let Err(e) = fs::create_dir(&dir) {
            return Err((
                created,
                format!("No se pudo crear directorio padre {}: {e}", dir.display()),
            ));
        }
        created.push(dir);
    }
    Ok(created)
}

pub fn apply_links(
    repo_root: &Path,
    specs: &[LinkSpec],
    dry_run: bool,
) -> Result<Vec<LinkOutcome>, String> {
    // 1. Fase Pre-flight: validar TODOS los enlaces sin mutar el sistema de archivos
    let mut prepared = Vec::with_capacity(specs.len());
    for spec in specs {
        let src = repo_root.join(&spec.source);
        if !src.exists() {
            return Err(format!(
                "El origen para el módulo '{}' no existe: {}",
                spec.module,
                src.display()
            ));
        }
        let canonical_src = fs::canonicalize(&src).map_err(|e| {
            format!(
                "No se pudo resolver la ruta canónica para '{}' ({}): {e}",
                spec.module,
                src.display()
            )
        })?;

        let dst = expand_home(&spec.target);
        verify_parent_creatable(&dst, &spec.module)?;

        let already_linked = fs::read_link(&dst)
            .map(|existing| existing == canonical_src)
            .unwrap_or(false);

        prepared.push(PreparedLink {
            module: spec.module.clone(),
            canonical_src,
            dst,
            already_linked,
        });
    }

    // 2. Fase Transaccional: aplicar mutaciones registrando cada operación para rollback
    let mut outcomes = Vec::with_capacity(prepared.len());
    let mut applied: Vec<AppliedOp> = Vec::new();
    let ts = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);

    for (idx, item) in prepared.into_iter().enumerate() {
        if item.already_linked {
            outcomes.push(LinkOutcome {
                module: item.module,
                source: item.canonical_src,
                target: item.dst,
                backup: None,
                status: "OK (ya enlazado)".to_string(),
            });
            continue;
        }

        let target_exists = item.dst.exists() || fs::symlink_metadata(&item.dst).is_ok();
        let planned_bak = if target_exists {
            let base = PathBuf::from(format!("{}.nimbo-bak-{}", item.dst.display(), ts));
            if base.exists() || fs::symlink_metadata(&base).is_ok() {
                Some(PathBuf::from(format!(
                    "{}.nimbo-bak-{}-{}",
                    item.dst.display(),
                    ts,
                    idx
                )))
            } else {
                Some(base)
            }
        } else {
            None
        };

        if dry_run {
            outcomes.push(LinkOutcome {
                module: item.module,
                source: item.canonical_src,
                target: item.dst,
                backup: planned_bak,
                status: "DRY-RUN (pendiente)".to_string(),
            });
            continue;
        }

        let parent = item.dst.parent().unwrap_or_else(|| Path::new("."));
        let created_dirs = match create_dirs_tracked(parent) {
            Ok(dirs) => dirs,
            Err((partial_dirs, err_msg)) => {
                applied.push(AppliedOp {
                    dst: item.dst,
                    symlink_created: false,
                    backup_path: None,
                    created_dirs: partial_dirs,
                });
                rollback_ops(applied);
                return Err(err_msg);
            }
        };

        let mut op = AppliedOp {
            dst: item.dst.clone(),
            symlink_created: false,
            backup_path: None,
            created_dirs,
        };

        if let Some(ref bak) = planned_bak {
            if let Err(e) = fs::rename(&item.dst, bak) {
                let msg = format!(
                    "Error creando backup de {} a {}: {e}",
                    item.dst.display(),
                    bak.display()
                );
                applied.push(op);
                rollback_ops(applied);
                return Err(msg);
            }
            op.backup_path = Some(bak.clone());
        }

        if let Err(e) = symlink(&item.canonical_src, &item.dst) {
            let msg = format!(
                "No se pudo crear symlink {} -> {}: {e}",
                item.dst.display(),
                item.canonical_src.display()
            );
            applied.push(op);
            rollback_ops(applied);
            return Err(msg);
        }
        op.symlink_created = true;
        applied.push(op);

        outcomes.push(LinkOutcome {
            module: item.module,
            source: item.canonical_src,
            target: item.dst,
            backup: planned_bak,
            status: "ENLAZADO".to_string(),
        });
    }

    Ok(outcomes)
}

/// Busca el respaldo más reciente (`<dst>.nimbo-bak-*` o `<dst>.bak`) generado por `nimbo link`.
fn find_latest_backup(dst: &Path) -> Option<PathBuf> {
    let parent = dst.parent()?;
    let file_name = dst.file_name()?.to_str()?;
    let nimbo_prefix = format!("{file_name}.nimbo-bak-");

    let mut nimbo_baks: Vec<PathBuf> = Vec::new();
    if let Ok(entries) = fs::read_dir(parent) {
        for entry in entries.flatten() {
            let fname = entry.file_name();
            if let Some(s) = fname.to_str()
                && s.starts_with(&nimbo_prefix)
            {
                nimbo_baks.push(entry.path());
            }
        }
    }
    if !nimbo_baks.is_empty() {
        nimbo_baks.sort();
        return nimbo_baks.pop();
    }

    let plain_bak = PathBuf::from(format!("{}.bak", dst.display()));
    if fs::symlink_metadata(&plain_bak).is_ok() {
        return Some(plain_bak);
    }
    None
}

fn resolve_symlink_destination(link_path: &Path, raw_target: &Path) -> PathBuf {
    let joined = if raw_target.is_absolute() {
        raw_target.to_path_buf()
    } else {
        link_path
            .parent()
            .unwrap_or_else(|| Path::new("."))
            .join(raw_target)
    };
    fs::canonicalize(&joined).unwrap_or(joined)
}

/// Desenlaza de forma segura los symlinks declarados en `manifests/packages.toml` ÚNICAMENTE
/// cuando la ruta existente es un symlink que apunta dentro de `repo_root`.
/// Jamás elimina archivos ni directorios regulares del usuario ni symlinks externos (ej. `/nix/store`).
pub fn unlink_links(
    repo_root: &Path,
    specs: &[LinkSpec],
    dry_run: bool,
) -> Result<Vec<UnlinkOutcome>, String> {
    let canonical_repo = fs::canonicalize(repo_root).map_err(|e| {
        format!(
            "No se pudo resolver repo_root canónico ({}): {e}",
            repo_root.display()
        )
    })?;

    let mut outcomes = Vec::with_capacity(specs.len());

    for spec in specs {
        let dst = expand_home(&spec.target);
        let meta = match fs::symlink_metadata(&dst) {
            Ok(m) => m,
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
                outcomes.push(UnlinkOutcome {
                    module: spec.module.clone(),
                    target: dst,
                    link_dest: None,
                    restored_backup: None,
                    unlinked: false,
                    status: "OMITIDO (no existe)".to_string(),
                });
                continue;
            }
            Err(e) => {
                return Err(format!(
                    "Error inspeccionando destino '{}' ({}): {e}",
                    spec.module,
                    dst.display()
                ));
            }
        };

        if !meta.file_type().is_symlink() {
            outcomes.push(UnlinkOutcome {
                module: spec.module.clone(),
                target: dst,
                link_dest: None,
                restored_backup: None,
                unlinked: false,
                status: "PROTEGIDO (no es symlink; archivo/directorio de usuario intacto)"
                    .to_string(),
            });
            continue;
        }

        let raw_link = fs::read_link(&dst).map_err(|e| {
            format!(
                "No se pudo leer symlink '{}' ({}): {e}",
                spec.module,
                dst.display()
            )
        })?;
        let resolved_dest = resolve_symlink_destination(&dst, &raw_link);

        if !resolved_dest.starts_with(&canonical_repo) {
            outcomes.push(UnlinkOutcome {
                module: spec.module.clone(),
                target: dst,
                link_dest: Some(resolved_dest),
                restored_backup: None,
                unlinked: false,
                status: "OMITIDO (symlink apunta fuera de repo_root)".to_string(),
            });
            continue;
        }

        let candidate_bak = find_latest_backup(&dst);

        if dry_run {
            let status = if candidate_bak.is_some() {
                "DRY-RUN (desenlazar y restaurar backup)".to_string()
            } else {
                "DRY-RUN (desenlazar)".to_string()
            };
            outcomes.push(UnlinkOutcome {
                module: spec.module.clone(),
                target: dst,
                link_dest: Some(resolved_dest),
                restored_backup: candidate_bak,
                unlinked: false,
                status,
            });
            continue;
        }

        fs::remove_file(&dst).map_err(|e| {
            format!(
                "Error eliminando symlink '{}' ({}): {e}",
                spec.module,
                dst.display()
            )
        })?;

        let mut restored = None;
        if let Some(bak) = candidate_bak
            && fs::symlink_metadata(&dst).is_err()
        {
            if let Err(e) = fs::rename(&bak, &dst) {
                return Err(format!(
                    "Symlink eliminado pero falló restaurar backup {} -> {}: {e}",
                    bak.display(),
                    dst.display()
                ));
            }
            restored = Some(bak);
        }

        let status = if restored.is_some() {
            "DESENLAZADO (backup restaurado)".to_string()
        } else {
            "DESENLAZADO".to_string()
        };

        outcomes.push(UnlinkOutcome {
            module: spec.module.clone(),
            target: dst,
            link_dest: Some(resolved_dest),
            restored_backup: restored,
            unlinked: true,
            status,
        });
    }

    Ok(outcomes)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::fs::PermissionsExt;

    fn make_temp_dir(label: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let dir = std::env::temp_dir().join(format!(
            "nimbo-linker-test-{label}-{}-{nanos}",
            std::process::id()
        ));
        fs::create_dir_all(&dir).expect("create temp dir");
        dir
    }

    #[test]
    fn test_preflight_aborts_before_any_mutation_on_missing_source() {
        let dir = make_temp_dir("preflight-missing");
        let src1 = dir.join("dots/mod1");
        fs::create_dir_all(&src1).unwrap();

        let dst1 = dir.join("out/mod1");
        let dst2 = dir.join("out/mod2");

        let specs = vec![
            LinkSpec {
                module: "mod1".to_string(),
                source: "dots/mod1".to_string(),
                target: dst1.to_string_lossy().into_owned(),
            },
            LinkSpec {
                module: "mod2".to_string(),
                source: "dots/missing".to_string(),
                target: dst2.to_string_lossy().into_owned(),
            },
        ];

        let res = apply_links(&dir, &specs, false);
        assert!(res.is_err());
        assert!(fs::symlink_metadata(&dst1).is_err());
        assert!(!dir.join("out").exists());

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_preflight_rejects_blocked_parent_directory() {
        let dir = make_temp_dir("preflight-blocked-parent");
        let src1 = dir.join("dots/mod1");
        let src2 = dir.join("dots/mod2");
        fs::create_dir_all(&src1).unwrap();
        fs::create_dir_all(&src2).unwrap();

        let blocker_file = dir.join("blocked_file");
        fs::write(&blocker_file, "not a directory").unwrap();

        let dst1 = dir.join("ok/mod1");
        let dst2 = blocker_file.join("nested/mod2");

        let specs = vec![
            LinkSpec {
                module: "mod1".to_string(),
                source: "dots/mod1".to_string(),
                target: dst1.to_string_lossy().into_owned(),
            },
            LinkSpec {
                module: "mod2".to_string(),
                source: "dots/mod2".to_string(),
                target: dst2.to_string_lossy().into_owned(),
            },
        ];

        let res = apply_links(&dir, &specs, false);
        assert!(res.is_err());
        assert!(fs::symlink_metadata(&dst1).is_err());

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_relative_repo_root_creates_canonical_absolute_symlink() {
        let dir = make_temp_dir("canonical-src");
        let src_file = dir.join("dots/nimbo/nimbo.conf");
        fs::create_dir_all(src_file.parent().unwrap()).unwrap();
        fs::write(&src_file, "appearance {}\n").unwrap();

        let relative_like_root = dir.join("dots").join("..");
        let dst = dir.join("home_cfg/nimbo.conf");
        let specs = vec![LinkSpec {
            module: "nimbo".to_string(),
            source: "dots/nimbo/nimbo.conf".to_string(),
            target: dst.to_string_lossy().into_owned(),
        }];

        let outcomes = apply_links(&relative_like_root, &specs, false).expect("link ok");
        assert_eq!(outcomes.len(), 1);
        let link_target = fs::read_link(&dst).expect("read symlink");
        assert!(link_target.is_absolute());
        assert_eq!(link_target, fs::canonicalize(&src_file).unwrap());
        assert_eq!(fs::read_to_string(&dst).unwrap(), "appearance {}\n");

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_midflight_failure_rolls_back_previous_links_and_backups() {
        let dir = make_temp_dir("rollback");
        let src1 = dir.join("dots/a.conf");
        let src2 = dir.join("dots/b.conf");
        fs::create_dir_all(src1.parent().unwrap()).unwrap();
        fs::write(&src1, "new-a").unwrap();
        fs::write(&src2, "new-b").unwrap();

        let dst1 = dir.join("cfg1/a.conf");
        fs::create_dir_all(dst1.parent().unwrap()).unwrap();
        fs::write(&dst1, "original-a").unwrap();

        let ro_parent = dir.join("readonly_parent");
        fs::create_dir_all(&ro_parent).unwrap();
        fs::set_permissions(&ro_parent, fs::Permissions::from_mode(0o555)).unwrap();
        let dst2 = ro_parent.join("b.conf");

        let specs = vec![
            LinkSpec {
                module: "m1".to_string(),
                source: "dots/a.conf".to_string(),
                target: dst1.to_string_lossy().into_owned(),
            },
            LinkSpec {
                module: "m2".to_string(),
                source: "dots/b.conf".to_string(),
                target: dst2.to_string_lossy().into_owned(),
            },
        ];

        let res = apply_links(&dir, &specs, false);
        let _ = fs::set_permissions(&ro_parent, fs::Permissions::from_mode(0o755));

        assert!(res.is_err());
        let meta1 = fs::symlink_metadata(&dst1).expect("dst1 restored");
        assert!(!meta1.file_type().is_symlink());
        assert_eq!(fs::read_to_string(&dst1).unwrap(), "original-a");

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_unlink_removes_repo_symlink_restores_backup_and_protects_regular_or_external() {
        let dir = make_temp_dir("unlink-safety");
        let repo = dir.join("repo");
        let ext = dir.join("external_store");
        let home = dir.join("home_cfg");
        fs::create_dir_all(repo.join("dots/kitty")).unwrap();
        fs::create_dir_all(repo.join("dots/nvim")).unwrap();
        fs::create_dir_all(repo.join("dots/hypr")).unwrap();
        fs::create_dir_all(&ext).unwrap();
        fs::create_dir_all(&home).unwrap();

        fs::write(repo.join("dots/kitty/kitty.conf"), "repo-kitty").unwrap();

        // 1. Pre-existing user dir backed up by apply_links -> restored on unlink
        let dst_kitty = home.join("kitty");
        fs::create_dir_all(&dst_kitty).unwrap();
        fs::write(dst_kitty.join("user.conf"), "my-custom-kitty").unwrap();

        // 2. Regular user directory (NEVER delete!)
        let dst_nvim = home.join("nvim");
        fs::create_dir_all(&dst_nvim).unwrap();
        fs::write(dst_nvim.join("init.lua"), "-- user regular file").unwrap();

        // 3. External symlink pointing outside repo_root (e.g. /nix/store) -> NEVER delete!
        let ext_target = ext.join("hypr_store");
        fs::create_dir_all(&ext_target).unwrap();
        let dst_hypr = home.join("hypr");
        symlink(&ext_target, &dst_hypr).unwrap();

        // Enlazar únicamente kitty con apply_links
        let link_specs = vec![LinkSpec {
            module: "kitty".to_string(),
            source: "dots/kitty".to_string(),
            target: dst_kitty.to_string_lossy().into_owned(),
        }];
        apply_links(&repo, &link_specs, false).expect("link kitty ok");
        assert!(
            fs::symlink_metadata(&dst_kitty)
                .unwrap()
                .file_type()
                .is_symlink()
        );

        let all_specs = vec![
            LinkSpec {
                module: "kitty".to_string(),
                source: "dots/kitty".to_string(),
                target: dst_kitty.to_string_lossy().into_owned(),
            },
            LinkSpec {
                module: "nvim".to_string(),
                source: "dots/nvim".to_string(),
                target: dst_nvim.to_string_lossy().into_owned(),
            },
            LinkSpec {
                module: "hypr".to_string(),
                source: "dots/hypr".to_string(),
                target: dst_hypr.to_string_lossy().into_owned(),
            },
        ];

        // Primero probar dry-run: nada cambia
        let dry = unlink_links(&repo, &all_specs, true).expect("dry-run unlink ok");
        assert!(!dry[0].unlinked);
        assert!(
            fs::symlink_metadata(&dst_kitty)
                .unwrap()
                .file_type()
                .is_symlink()
        );

        // Ahora ejecutar unlink real
        let res = unlink_links(&repo, &all_specs, false).expect("unlink ok");
        assert!(res[0].unlinked);
        assert!(res[0].restored_backup.is_some());
        assert!(!res[1].unlinked);
        assert!(res[1].status.contains("PROTEGIDO"));
        assert!(!res[2].unlinked);
        assert!(res[2].status.contains("fuera de repo_root"));

        // Verificar que kitty restauró el directorio original del usuario
        let kitty_meta = fs::symlink_metadata(&dst_kitty).unwrap();
        assert!(!kitty_meta.file_type().is_symlink());
        assert_eq!(
            fs::read_to_string(dst_kitty.join("user.conf")).unwrap(),
            "my-custom-kitty"
        );

        // Verificar que nvim (directorio regular) e hypr (symlink externo) siguen intactos
        assert_eq!(
            fs::read_to_string(dst_nvim.join("init.lua")).unwrap(),
            "-- user regular file"
        );
        assert!(
            fs::symlink_metadata(&dst_hypr)
                .unwrap()
                .file_type()
                .is_symlink()
        );

        let _ = fs::remove_dir_all(&dir);
    }
}
