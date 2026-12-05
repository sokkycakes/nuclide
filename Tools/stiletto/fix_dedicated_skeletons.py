"""Apply the dedicated skeleton lifetime fix to the canonical FTE worktree.

Run before build_engine.sh --server. Existing unrelated engine edits are preserved.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ENGINE = ROOT.parent / 'workspace/fteqw/_worktrees/webcore-cpu-renderer/engine'


def main():
    allocator = ENGINE / 'client/pr_skelobj.c'
    physics = ENGINE / 'server/sv_phys.c'
    alloc_text = allocator.read_text()
    phys_text = physics.read_text()
    old_bound = 'for (skelidx = 0; skelidx <= MAX_SKEL_OBJECTS; skelidx++)'
    new_bound = 'for (skelidx = 0; skelidx < MAX_SKEL_OBJECTS; skelidx++)'
    if old_bound in alloc_text:
        assert alloc_text.count(old_bound) == 1
        alloc_text = alloc_text.replace(old_bound, new_bound)
    else:
        assert new_bound in alloc_text, 'Unexpected skeletal allocator layout'
    # Replace the earlier, unbuilt fix that reclaimed only after all substeps.
    earlier = '''#if defined(SKELETALOBJECTS) || defined(RAGDOLL)
\t/* skel_delete only marks a skeleton as pending. CSQC and menu worlds run
\t * skel_dodelete every frame, which on a listen server also happens to
\t * reclaim server skeletons. A dedicated server never did, so every
\t * server-side skel_create consumed a slot for the rest of the map. */
\tskel_dodelete(&sv.world);
#endif
'''
    if earlier in phys_text:
        phys_text = phys_text.replace(earlier, '')
    marker = '\t\tsv.world.physicstime += host_frametime;\n\t}\n\thost_frametime = trueframetime;\n\treturn moved;'
    replacement = '''#if defined(SKELETALOBJECTS) || defined(RAGDOLL)
\t\t/* skel_delete defers reclamation. Dedicated servers have no CSQC/menu
\t\t * frame to drain it. Reclaim after each completed physics step, before
\t\t * the next StartFrame (including catch-up steps) can allocate again. */
\t\tskel_dodelete(&sv.world);
#endif
''' + marker
    if replacement not in phys_text:
        assert phys_text.count(marker) == 1, 'Unexpected server physics layout'
        phys_text = phys_text.replace(marker, replacement)
    for path, content in ((allocator, alloc_text), (physics, phys_text)):
        if content != path.read_text():
            # Retain each source file's existing line endings.
            newline = b'\r\n' if b'\r\n' in path.read_bytes() else b'\n'
            path.write_bytes(content.encode().replace(b'\n', newline))
            print('Updated', path)


if __name__ == '__main__':
    main()
