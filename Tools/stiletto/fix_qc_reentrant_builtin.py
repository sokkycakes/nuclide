"""Keep the QC caller stable when a renderer builtin re-enters the same VM."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ENGINE = ROOT.parent / 'workspace/fteqw/_worktrees/webcore-cpu-renderer'
path = ENGINE / 'engine/qclib/execloop.h'
source = path.read_text()
marker = 'A builtin may re-enter QC (e.g. shader generation during gecko_create).'
if marker not in source:
    backup = ROOT / 'worldsrc/build/csqc-weapon-constructor/engine-before/execloop.h'
    backup.parent.mkdir(parents=True, exist_ok=True)
    if not backup.exists():
        backup.write_text(source)
    old = '\t\t\tint newpr;\n\t\t\tunsigned int fnum;'
    assert source.count(old) == 1
    source = source.replace(old, '\t\t\tint newpr;\n\t\t\tint callerprogs;\n\t\t\tunsigned int fnum;')
    old = '\t\t\tprogfuncs->funcs.callprogs=prinst.pr_typecurrent;'
    assert source.count(old) == 1
    source = source.replace(old, '\t\t\tcallerprogs = prinst.pr_typecurrent;\n\t\t\tprogfuncs->funcs.callprogs=callerprogs;')
    old = '\t\t\t\tPR_SwitchProgsParms(progfuncs, (progsnum_t)progfuncs->funcs.callprogs);'
    assert source.count(old) == 1
    source = source.replace(old, '''\t\t\t\t/* A builtin may re-enter QC (e.g. shader generation during gecko_create).
                 * Nested calls overwrite the public callprogs field. Restore the
                 * actual caller before continuing or unwinding its local stack. */
                progfuncs->funcs.callprogs = callerprogs;
                PR_SwitchProgsParms(progfuncs, (progsnum_t)callerprogs);''')
    path.write_text(source)
    # Existing generated make dependencies use a different absolute spelling
    # for the object target; touch its translation unit to force recompilation.
    (ENGINE / 'engine/qclib/pr_exec.c').touch()
    print('Preserved QC caller across reentrant builtins.')
