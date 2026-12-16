"""Check shipped Juliet animation data without launching a game or requiring Blender."""
import math
from pathlib import Path
import re
import unittest

from retarget_iqm import (DAMUS_GRAPH_CLIPS, IQMFile, PROFILES, damus_contacts,
                          qdot, qrot, vdot, vnorm, vsub)

MODELS = Path(__file__).resolve().parents[1] / 'base/models/player'


def poses(model, name):
    clip = model.amap[name]
    for i in range(clip['num_frames']):
        yield model.fk(model.decode_frame(clip['first_frame'] + i))


class JulietRetarget(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.hero = IQMFile(MODELS / 'damus.iqm')
        cls.runner = IQMFile(MODELS / 'clazy_runner.iqm')

    def test_graph_bindings(self):
        graph = (MODELS / 'damus.animgraph').read_text()
        clips = dict(re.findall(r'^\s*clip\s+(\S+)\s+(\S+)', graph, re.M))
        self.assertEqual(clips['c_melee'], 'ag_strike')
        self.assertRegex(graph, r'on\s+strike\s+c_melee\s+mask upper\b')
        self.assertNotRegex(graph, r'on\s+(knife|blade)\s+')
        for move in ('knife', 'blade'):
            self.assertIn('pd_psycho_' + move, self.hero.amap)
        self.assertRegex(graph, r'clip\s+c_air_down\s+ag_fall\s+oneshot')
        self.assertEqual(DAMUS_GRAPH_CLIPS['ag_fall'], 'a03jumpf.nuanmb.001')
        fall = list(poses(self.hero, 'ag_fall'))
        self.assertEqual(fall, list(poses(self.hero, 'ag_jump'))[-len(fall):])
        self.assertFalse(set(clips.values()) - self.hero.amap.keys())

    def test_layer_space(self):
        # The Waist mask replaces the torso without replacing its parent.
        # Every locomotion and charge frame must agree on the parent's axes.
        hip = self.hero.jmap['Hip']
        ref = next(poses(self.hero, 'ag_idle'))[1][hip]
        for name in [*DAMUS_GRAPH_CLIPS, 'ag_crouch_walk', 'Mvm_Walk_Front_L',
                     'Mvm_Walk_Front_R', 'Attack_Hand_Ready', 'Dam_Stand_Stumble']:
            for _, rot, _ in poses(self.hero, name):
                self.assertGreater(abs(qdot(ref, rot[hip])), .99999, name)

    def test_runner_motion(self):
        # Limits cover the measured joint direction differences between rigs.
        names = self.hero.amap.keys() & self.runner.amap.keys()
        self.assertIn('Attack_Hand_1R', names)
        for name in names:
            for key in ('framerate', 'num_frames', 'flags'):
                self.assertEqual(self.hero.amap[name][key], self.runner.amap[name][key], name)
            for (src, _, _), (dst, _, _) in zip(poses(self.runner, name), poses(self.hero, name)):
                for a, b, axis in PROFILES['damus']['bone_map']:
                    if not axis:
                        continue
                    # The longer cannon must clear the floor during the slide.
                    if name.startswith('Esc_Slide_') and b in ('ShoulderR', 'ArmR', 'HandR'):
                        continue
                    x, y, _ = axis
                    u = vnorm(vsub(src[self.runner.jmap[x]], src[self.runner.jmap[a]]))
                    v = vnorm(vsub(dst[self.hero.jmap[y]], dst[self.hero.jmap[b]]))
                    self.assertGreater(vdot(u, v), math.cos(math.radians(6)), (name, b))

    def test_ground_contacts(self):
        contacts = damus_contacts(self.hero)
        for name in ('ag_crouch_walk', 'Mvm_Walk_Front_L', 'Mvm_Walk_Front_R',
                     'Attack_Hand_1R', 'Esc_Slide_Start', 'Esc_Slide_Loop', 'Esc_Slide_End'):
            for pos, rot, _ in poses(self.hero, name):
                floor = min(sum(w * (pos[j][2] + qrot(rot[j], v)[2]) for j, w, v in vertex)
                            for vertex in contacts)
                self.assertAlmostEqual(floor, -36, delta=.02, msg=name)
                if name.startswith('Esc_Slide_'):
                    arm, hand = (pos[self.hero.jmap[j]] for j in ('ArmR', 'HandR'))
                    tip_z = arm[2] + 30 * vnorm(vsub(hand, arm))[2]
                    self.assertGreaterEqual(tip_z - 6, -36.02, name)


if __name__ == '__main__':
    unittest.main()
