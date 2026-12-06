
/* WARNING: Removing unreachable block (ram,0x8c0c5c02) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b54) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b4c) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b6e) */
/* WARNING: Removing unreachable block (ram,0x8c0c5ba2) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b66) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b26) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b9e) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b74) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b50) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b36) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b18) */
/* WARNING: Removing unreachable block (ram,0x8c0c5ad4) */
/* WARNING: Removing unreachable block (ram,0x8c0c5ac8) */
/* WARNING: Removing unreachable block (ram,0x8c0c5a8c) */
/* WARNING: Removing unreachable block (ram,0x8c0c5a8e) */
/* WARNING: Removing unreachable block (ram,0x8c0c5ad0) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b20) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b44) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b62) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b8e) */
/* WARNING: Removing unreachable block (ram,0x8c0c5bb8) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b4a) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b88) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b1a) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b40) */
/* WARNING: Removing unreachable block (ram,0x8c0c5bac) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b9a) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b30) */
/* WARNING: Removing unreachable block (ram,0x8c0c5c04) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b98) */
/* WARNING: Removing unreachable block (ram,0x8c0c5bb4) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b7e) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b3a) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b92) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b58) */
/* WARNING: Removing unreachable block (ram,0x8c0c5b86) */
/* WARNING: Globals starting with '_' overlap smaller symbols at the same address */

void FUN_8c0c5a8c(undefined4 *param_1,undefined4 param_2)

{
  int iVar1;
  undefined4 uVar2;
  int iVar3;
  undefined1 *puVar4;
  int iVar5;
  int iVar6;
  int iVar7;
  float *pfVar8;
  float fVar9;
  float fVar10;
  float fVar11;
  float local_28;
  
  iVar1 = -DAT_8c0c5c08;
  (*(code *)PTR_FUN_8c0c5c0c)(*param_1);
  if (param_1[1] != 0) {
    pfVar8 = (float *)(&stack0x00000054 + iVar1);
    iVar7 = 0;
    uVar2 = (*(code *)PTR_FUN_8c0c5c10)(8);
    *(undefined4 *)(&stack0xffffffe4 + iVar1) = uVar2;
    fVar11 = DAT_8c0c5c14._4_4_;
    if (param_1[4] == 0) {
      fVar11 = -DAT_8c0c5c14._4_4_;
    }
    *(undefined4 *)(&stack0xffffffe0 + iVar1) = 0x1332;
    iVar6 = 0;
    *(undefined4 *)(&stack0xffffffdc + iVar1) = 0xe38;
    *(undefined4 *)((int)&local_28 + iVar1) = 0xff4080ff;
    fVar10 = (float)DAT_8c0c5c14;
    do {
      iVar5 = iVar7 + *(int *)(&stack0xffffffe0 + iVar1);
      iVar3 = iVar7 + *(int *)(&stack0xffffffdc + iVar1);
      if (param_1[4] != 0) {
        iVar5 = -iVar5;
        iVar3 = -iVar3;
      }
      fVar9 = (float)(*(code *)PTR_FUN_8c0c5c1c)(iVar5);
      *pfVar8 = fVar9 * _DAT_8c0c5c20 + fVar11;
      pfVar8[1] = 0.0;
      fVar9 = (float)(*(code *)PTR_FUN_8c0c5c24)(iVar5);
      pfVar8[2] = (fVar9 * _DAT_8c0c5c20 - DAT_8c0c5c28) + DAT_8c0c5c2c;
      pfVar8[3] = fVar10;
      pfVar8[4] = DAT_8c0c5c30;
      pfVar8[5] = *(float *)((int)&local_28 + iVar1);
      fVar9 = (float)(*(code *)PTR_FUN_8c0c5c1c)(iVar3);
      pfVar8[6] = fVar9 * _DAT_8c0c5c34 + fVar11;
      pfVar8[7] = 0.0;
      fVar9 = (float)(*(code *)PTR_FUN_8c0c5c24)(iVar3);
      iVar7 = iVar7 + *(int *)(&stack0xffffffe4 + iVar1);
      pfVar8[8] = (fVar9 * _DAT_8c0c5c34 - DAT_8c0c5c28) + DAT_8c0c5c2c;
      pfVar8[9] = fVar10;
      iVar6 = iVar6 + 1;
      pfVar8[10] = _DAT_8c0c5c38;
      pfVar8[0xb] = -NAN;
      pfVar8 = pfVar8 + 0xc;
      fVar10 = fVar10 + DAT_8c0c5c3c;
    } while (iVar6 < 9);
    (*(code *)PTR_FUN_8c0c5c40)(&stack0x00000054 + iVar1,0x12);
    puVar4 = &stack0xffffffe8 + iVar1;
    iVar7 = (int)&local_28 + DAT_8c0c5c44 + iVar1;
    iVar6 = 8;
    do {
      (*(code *)PTR_FUN_8c0c5c48)(param_2,iVar7,puVar4);
      iVar6 = iVar6 + -1;
      puVar4 = puVar4 + 0xc;
      iVar7 = iVar7 + -0x30;
    } while (-1 < iVar6);
    (*(code *)PTR_FUN_8c0c5c4c)(*param_1,&stack0xffffffe8 + iVar1);
  }
  return;
}

