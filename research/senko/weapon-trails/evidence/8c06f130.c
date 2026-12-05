
/* WARNING: Removing unreachable block (ram,0x8c06f1f8) */
/* WARNING: Removing unreachable block (ram,0x8c06f1e8) */
/* WARNING: Removing unreachable block (ram,0x8c06f1e4) */
/* WARNING: Removing unreachable block (ram,0x8c06f1fc) */
/* WARNING: Removing unreachable block (ram,0x8c06f1f6) */
/* WARNING: Removing unreachable block (ram,0x8c06f1e6) */
/* WARNING: Removing unreachable block (ram,0x8c06f1da) */
/* WARNING: Removing unreachable block (ram,0x8c06f1d6) */
/* WARNING: Removing unreachable block (ram,0x8c06f1cc) */
/* WARNING: Removing unreachable block (ram,0x8c06f1c2) */
/* WARNING: Removing unreachable block (ram,0x8c06f1b2) */
/* WARNING: Removing unreachable block (ram,0x8c06f1ae) */
/* WARNING: Removing unreachable block (ram,0x8c06f1aa) */
/* WARNING: Removing unreachable block (ram,0x8c06f190) */
/* WARNING: Removing unreachable block (ram,0x8c06f186) */
/* WARNING: Removing unreachable block (ram,0x8c06f182) */
/* WARNING: Removing unreachable block (ram,0x8c06f176) */
/* WARNING: Removing unreachable block (ram,0x8c06f16e) */
/* WARNING: Removing unreachable block (ram,0x8c06f158) */
/* WARNING: Removing unreachable block (ram,0x8c06f142) */
/* WARNING: Removing unreachable block (ram,0x8c06f13a) */
/* WARNING: Removing unreachable block (ram,0x8c06f13c) */
/* WARNING: Removing unreachable block (ram,0x8c06f144) */
/* WARNING: Removing unreachable block (ram,0x8c06f16c) */
/* WARNING: Removing unreachable block (ram,0x8c06f174) */
/* WARNING: Removing unreachable block (ram,0x8c06f17e) */
/* WARNING: Removing unreachable block (ram,0x8c06f184) */
/* WARNING: Removing unreachable block (ram,0x8c06f18e) */
/* WARNING: Removing unreachable block (ram,0x8c06f1a8) */
/* WARNING: Removing unreachable block (ram,0x8c06f1ac) */
/* WARNING: Removing unreachable block (ram,0x8c06f1b0) */
/* WARNING: Removing unreachable block (ram,0x8c06f1b6) */
/* WARNING: Removing unreachable block (ram,0x8c06f1c4) */
/* WARNING: Removing unreachable block (ram,0x8c06f1d2) */
/* WARNING: Removing unreachable block (ram,0x8c06f1d8) */
/* WARNING: Removing unreachable block (ram,0x8c06f1e2) */
/* WARNING: Removing unreachable block (ram,0x8c06f1ea) */
/* WARNING: Removing unreachable block (ram,0x8c06f206) */
/* WARNING: Removing unreachable block (ram,0x8c06f1fe) */
/* WARNING: Removing unreachable block (ram,0x8c06f20a) */
/* WARNING: Removing unreachable block (ram,0x8c06f1de) */
/* WARNING: Removing unreachable block (ram,0x8c06f202) */
/* WARNING: Removing unreachable block (ram,0x8c06f1f4) */
/* WARNING: Removing unreachable block (ram,0x8c06f1fa) */
/* WARNING: Globals starting with '_' overlap smaller symbols at the same address */

void FUN_8c06f130(undefined8 param_1,float *param_2,int param_3,int param_4,int param_5)

{
  float fVar1;
  uint uVar2;
  float *pfVar3;
  int iVar4;
  float *pfVar5;
  float *pfVar6;
  float *pfVar7;
  float fVar8;
  float fVar9;
  float fVar10;
  float fVar11;
  float fVar12;
  float fVar13;
  float fVar14;
  float fVar15;
  
  fVar1 = _DAT_8c06f238;
  fVar11 = (float)((ulonglong)param_1 >> 0x20);
  if ((float)DAT_8c06f228 < fVar11) {
    fVar11 = fVar11 + DAT_8c06f228._4_4_;
  }
  uVar2 = param_5 - 2;
  if ((uint)(int)fVar11 < uVar2) {
    uVar2 = (int)fVar11;
  }
  fVar8 = (float)(int)uVar2;
  if (fVar8 < 0.0) {
    fVar8 = fVar8 + _DAT_8c06f230;
  }
  fVar11 = fVar11 - fVar8;
  fVar8 = fVar11 * fVar11;
  pfVar7 = (float *)(param_4 * uVar2 + param_3);
  pfVar6 = (float *)((int)pfVar7 + param_4);
  fVar13 = fVar8 * fVar11;
  fVar10 = (fVar8 * DAT_8c06f234 - fVar13) - fVar13;
  pfVar3 = (float *)((int)pfVar7 - param_4);
  pfVar5 = (float *)((int)pfVar6 + param_4);
  iVar4 = 3;
  do {
    fVar9 = *pfVar6;
    fVar15 = *pfVar7;
    fVar12 = fVar9 - fVar15;
    fVar14 = fVar12;
    if (uVar2 != 0) {
      fVar14 = ((fVar15 - *pfVar3) + fVar12) * fVar1;
    }
    if (param_5 - 2U != uVar2) {
      fVar12 = ((*pfVar5 - fVar9) + fVar12) * fVar1;
    }
    *param_2 = fVar12 * (fVar13 - fVar8) +
               fVar14 * (((fVar13 - fVar8) - fVar8) + fVar11) +
               fVar9 * fVar10 + fVar15 * (1.0 - fVar10);
    iVar4 = iVar4 + -1;
    pfVar7 = pfVar7 + 1;
    pfVar3 = pfVar3 + 1;
    pfVar6 = pfVar6 + 1;
    pfVar5 = pfVar5 + 1;
    param_2 = param_2 + 1;
  } while (0 < iVar4);
  return;
}

