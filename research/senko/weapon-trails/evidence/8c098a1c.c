
/* WARNING: Removing unreachable block (ram,0x8c098bc8) */
/* WARNING: Removing unreachable block (ram,0x8c098bee) */
/* WARNING: Removing unreachable block (ram,0x8c098b7a) */
/* WARNING: Removing unreachable block (ram,0x8c098bdc) */
/* WARNING: Removing unreachable block (ram,0x8c098bb6) */
/* WARNING: Removing unreachable block (ram,0x8c098b76) */
/* WARNING: Removing unreachable block (ram,0x8c098c00) */
/* WARNING: Removing unreachable block (ram,0x8c098be4) */
/* WARNING: Removing unreachable block (ram,0x8c098bcc) */
/* WARNING: Removing unreachable block (ram,0x8c098bba) */
/* WARNING: Removing unreachable block (ram,0x8c098ba2) */
/* WARNING: Removing unreachable block (ram,0x8c098b7e) */
/* WARNING: Removing unreachable block (ram,0x8c098b72) */
/* WARNING: Removing unreachable block (ram,0x8c098b60) */
/* WARNING: Removing unreachable block (ram,0x8c098af6) */
/* WARNING: Removing unreachable block (ram,0x8c098aee) */
/* WARNING: Removing unreachable block (ram,0x8c098ae4) */
/* WARNING: Removing unreachable block (ram,0x8c098ad8) */
/* WARNING: Removing unreachable block (ram,0x8c098a78) */
/* WARNING: Removing unreachable block (ram,0x8c098a1c) */
/* WARNING: Removing unreachable block (ram,0x8c098a4a) */
/* WARNING: Removing unreachable block (ram,0x8c098ad2) */
/* WARNING: Removing unreachable block (ram,0x8c098adc) */
/* WARNING: Removing unreachable block (ram,0x8c098ae8) */
/* WARNING: Removing unreachable block (ram,0x8c098af2) */
/* WARNING: Removing unreachable block (ram,0x8c098b5e) */
/* WARNING: Removing unreachable block (ram,0x8c098b68) */
/* WARNING: Removing unreachable block (ram,0x8c098b7c) */
/* WARNING: Removing unreachable block (ram,0x8c098b9c) */
/* WARNING: Removing unreachable block (ram,0x8c098bb2) */
/* WARNING: Removing unreachable block (ram,0x8c098bc2) */
/* WARNING: Removing unreachable block (ram,0x8c098bda) */
/* WARNING: Removing unreachable block (ram,0x8c098bf8) */
/* WARNING: Removing unreachable block (ram,0x8c098b66) */
/* WARNING: Removing unreachable block (ram,0x8c098ba4) */
/* WARNING: Removing unreachable block (ram,0x8c098bd2) */
/* WARNING: Removing unreachable block (ram,0x8c098c04) */
/* WARNING: Removing unreachable block (ram,0x8c098bbc) */
/* WARNING: Removing unreachable block (ram,0x8c098b84) */
/* WARNING: Removing unreachable block (ram,0x8c098c50) */
/* WARNING: Removing unreachable block (ram,0x8c098bf6) */
/* WARNING: Removing unreachable block (ram,0x8c098bfc) */
/* WARNING: Removing unreachable block (ram,0x8c098bbe) */
/* WARNING: Removing unreachable block (ram,0x8c098a9c) */
/* WARNING: Removing unreachable block (ram,0x8c098b9a) */
/* WARNING: Removing unreachable block (ram,0x8c098bd6) */
/* WARNING: Removing unreachable block (ram,0x8c098bae) */
/* WARNING: Removing unreachable block (ram,0x8c098bc0) */
/* WARNING: Removing unreachable block (ram,0x8c098bd4) */
/* WARNING: Removing unreachable block (ram,0x8c098bf2) */
/* WARNING: Removing unreachable block (ram,0x8c098c06) */
/* WARNING: Globals starting with '_' overlap smaller symbols at the same address */

void FUN_8c098a1c(int param_1)

{
  undefined4 uVar1;
  float fVar2;
  float *pfVar3;
  int iVar4;
  undefined4 *puVar5;
  undefined4 *puVar6;
  float *pfVar7;
  uint uVar8;
  float *pfVar9;
  int iVar10;
  float *pfVar11;
  float *pfVar12;
  float fVar13;
  float fVar14;
  float fVar15;
  
  uVar8 = *(uint *)(param_1 + 0x1c);
  if (1 < uVar8) {
    puVar5 = *(undefined4 **)(param_1 + 0x3c);
    puVar6 = *(undefined4 **)(param_1 + 0x14);
    while (uVar8 = uVar8 - 1, 0 < (int)uVar8) {
      iVar10 = *(int *)(param_1 + 0x14);
      for (iVar4 = *(int *)(param_1 + 0x18); 0 < iVar4; iVar4 = iVar4 + -1) {
        uVar1 = puVar6[1];
        *puVar5 = *puVar6;
        puVar5[1] = uVar1;
        puVar5[2] = puVar6[2];
        puVar5 = puVar5 + 3;
        puVar6 = puVar6 + 3;
      }
      for (iVar4 = *(int *)(param_1 + 0x18); 0 < iVar4; iVar4 = iVar4 + -1) {
        (*(code *)PTR_FUN_8c098c58)
                  (puVar5,iVar10,*(int *)(param_1 + 0x18) * 0xc,*(undefined4 *)(param_1 + 0x1c));
        puVar5 = puVar5 + 3;
        iVar10 = iVar10 + 0xc;
      }
    }
    for (iVar4 = *(int *)(param_1 + 0x18); 0 < iVar4; iVar4 = iVar4 + -1) {
      uVar1 = puVar6[1];
      *puVar5 = *puVar6;
      puVar5[1] = uVar1;
      puVar5[2] = puVar6[2];
      puVar5 = puVar5 + 3;
      puVar6 = puVar6 + 3;
    }
    puVar5 = *(undefined4 **)(param_1 + 0x10);
    iVar4 = *(int *)(param_1 + 0x1c) * 2 + -1;
    puVar6 = *(undefined4 **)(param_1 + 0x3c);
    if (0 < iVar4) {
      do {
        *puVar5 = *puVar6;
        iVar4 = iVar4 + -1;
        puVar5[1] = puVar6[1];
        puVar5[2] = puVar6[2];
        puVar5[4] = *(undefined4 *)(param_1 + 0x2c);
        puVar5[5] = *(undefined4 *)(param_1 + 0x34);
        puVar5 = puVar5 + 0xc;
        puVar6 = puVar6 + *(int *)(param_1 + 0x18) * 3;
      } while (0 < iVar4);
    }
    iVar4 = 0xc;
    for (uVar8 = 1; uVar8 < *(uint *)(param_1 + 0x18); uVar8 = uVar8 + 1) {
      pfVar9 = (float *)(*(int *)(param_1 + 0x3c) + iVar4);
      pfVar11 = pfVar9 + -3;
      pfVar7 = (float *)((uVar8 & 1) * 0x18 + *(int *)(param_1 + 0x10));
      pfVar12 = (float *)((uVar8 - 1 & 1) * 0x18 + *(int *)(param_1 + 0x10));
      fVar13 = (float)(int)(*(uint *)(param_1 + 0x18) - 1);
      if (fVar13 < 0.0) {
        fVar13 = fVar13 + DAT_8c098c5c;
      }
      fVar15 = *(float *)(param_1 + 0x30) * ((float)(int)uVar8 / fVar13) +
               *(float *)(param_1 + 0x2c);
      fVar2 = (float)(*(code *)PTR_FUN_8c098c60)
                               (*(undefined4 *)(param_1 + 0x34),*(undefined4 *)(param_1 + 0x38));
      iVar10 = *(int *)(param_1 + 0x1c) * 2;
      fVar13 = 1.0;
      fVar14 = (float)(iVar10 + -2);
      if (fVar14 < 0.0) {
        fVar14 = fVar14 + DAT_8c098c5c;
      }
      while (iVar10 = iVar10 + -1, 0 < iVar10) {
        *pfVar7 = (*pfVar9 - *pfVar11) * fVar13 + *pfVar12;
        pfVar7[1] = (pfVar9[1] - pfVar11[1]) * fVar13 + pfVar12[1];
        pfVar3 = pfVar12 + 2;
        pfVar12 = pfVar12 + 0xc;
        pfVar7[2] = (pfVar9[2] - pfVar11[2]) * fVar13 + *pfVar3;
        pfVar7[4] = fVar15;
        fVar13 = fVar13 - 1.0 / fVar14;
        pfVar7[5] = fVar2;
        pfVar7 = pfVar7 + 0xc;
        pfVar11 = pfVar11 + *(int *)(param_1 + 0x18) * 3;
        pfVar9 = pfVar9 + *(int *)(param_1 + 0x18) * 3;
      }
      (*(code *)PTR_FUN_8c098c64)
                (*(undefined4 *)(param_1 + 0x10),(*(int *)(param_1 + 0x1c) * 2 + -1) * 2 + -1);
      iVar4 = iVar4 + 0xc;
    }
  }
  return;
}

