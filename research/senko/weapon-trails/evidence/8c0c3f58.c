
/* WARNING: Removing unreachable block (ram,0x8c0c44a4) */
/* WARNING: Removing unreachable block (ram,0x8c0c4496) */
/* WARNING: Removing unreachable block (ram,0x8c0c4484) */
/* WARNING: Removing unreachable block (ram,0x8c0c4470) */
/* WARNING: Removing unreachable block (ram,0x8c0c446c) */
/* WARNING: Removing unreachable block (ram,0x8c0c4466) */
/* WARNING: Removing unreachable block (ram,0x8c0c445e) */
/* WARNING: Removing unreachable block (ram,0x8c0c4458) */
/* WARNING: Removing unreachable block (ram,0x8c0c43da) */
/* WARNING: Removing unreachable block (ram,0x8c0c43d2) */
/* WARNING: Removing unreachable block (ram,0x8c0c43cc) */
/* WARNING: Removing unreachable block (ram,0x8c0c43c6) */
/* WARNING: Removing unreachable block (ram,0x8c0c439a) */
/* WARNING: Removing unreachable block (ram,0x8c0c4384) */
/* WARNING: Removing unreachable block (ram,0x8c0c437a) */
/* WARNING: Removing unreachable block (ram,0x8c0c436a) */
/* WARNING: Removing unreachable block (ram,0x8c0c4192) */
/* WARNING: Removing unreachable block (ram,0x8c0c41ca) */
/* WARNING: Removing unreachable block (ram,0x8c0c41c6) */
/* WARNING: Removing unreachable block (ram,0x8c0c41d6) */
/* WARNING: Removing unreachable block (ram,0x8c0c417a) */
/* WARNING: Removing unreachable block (ram,0x8c0c41c0) */
/* WARNING: Removing unreachable block (ram,0x8c0c41ac) */
/* WARNING: Removing unreachable block (ram,0x8c0c418a) */
/* WARNING: Removing unreachable block (ram,0x8c0c4176) */
/* WARNING: Removing unreachable block (ram,0x8c0c416e) */
/* WARNING: Removing unreachable block (ram,0x8c0c416a) */
/* WARNING: Removing unreachable block (ram,0x8c0c4138) */
/* WARNING: Removing unreachable block (ram,0x8c0c3f94) */
/* WARNING: Removing unreachable block (ram,0x8c0c3f86) */
/* WARNING: Removing unreachable block (ram,0x8c0c3f58) */
/* WARNING: Removing unreachable block (ram,0x8c0c3f8e) */
/* WARNING: Removing unreachable block (ram,0x8c0c407c) */
/* WARNING: Removing unreachable block (ram,0x8c0c4164) */
/* WARNING: Removing unreachable block (ram,0x8c0c416c) */
/* WARNING: Removing unreachable block (ram,0x8c0c4172) */
/* WARNING: Removing unreachable block (ram,0x8c0c417c) */
/* WARNING: Removing unreachable block (ram,0x8c0c41a0) */
/* WARNING: Removing unreachable block (ram,0x8c0c41b6) */
/* WARNING: Removing unreachable block (ram,0x8c0c41d2) */
/* WARNING: Removing unreachable block (ram,0x8c0c41ae) */
/* WARNING: Removing unreachable block (ram,0x8c0c418c) */
/* WARNING: Removing unreachable block (ram,0x8c0c4184) */
/* WARNING: Removing unreachable block (ram,0x8c0c41a4) */
/* WARNING: Removing unreachable block (ram,0x8c0c4328) */
/* WARNING: Removing unreachable block (ram,0x8c0c4376) */
/* WARNING: Removing unreachable block (ram,0x8c0c4380) */
/* WARNING: Removing unreachable block (ram,0x8c0c4386) */
/* WARNING: Removing unreachable block (ram,0x8c0c439e) */
/* WARNING: Removing unreachable block (ram,0x8c0c43ca) */
/* WARNING: Removing unreachable block (ram,0x8c0c43d0) */
/* WARNING: Removing unreachable block (ram,0x8c0c43d4) */
/* WARNING: Removing unreachable block (ram,0x8c0c43dc) */
/* WARNING: Removing unreachable block (ram,0x8c0c445c) */
/* WARNING: Removing unreachable block (ram,0x8c0c4464) */
/* WARNING: Removing unreachable block (ram,0x8c0c4468) */
/* WARNING: Removing unreachable block (ram,0x8c0c446e) */
/* WARNING: Removing unreachable block (ram,0x8c0c4480) */
/* WARNING: Removing unreachable block (ram,0x8c0c4486) */
/* WARNING: Removing unreachable block (ram,0x8c0c4498) */
/* WARNING: Removing unreachable block (ram,0x8c0c4522) */
/* WARNING: Removing unreachable block (ram,0x8c0c41d4) */
/* WARNING: Removing unreachable block (ram,0x8c0c41aa) */
/* WARNING: Removing unreachable block (ram,0x8c0c41bc) */
/* WARNING: Removing unreachable block (ram,0x8c0c41b2) */
/* WARNING: Removing unreachable block (ram,0x8c0c41be) */

void FUN_8c0c3f58(undefined4 param_1,int param_2)

{
  bool bVar1;
  undefined *puVar2;
  uint uVar3;
  float *pfVar4;
  int iVar5;
  int iVar6;
  float *pfVar7;
  undefined *puVar8;
  int iVar9;
  float fVar10;
  float fVar11;
  float fVar12;
  undefined4 uVar13;
  undefined8 uVar14;
  undefined1 auStack_a0 [48];
  undefined1 auStack_70 [16];
  undefined1 auStack_60 [8];
  float fStack_58;
  float fStack_48;
  float fStack_38;
  
  (*(code *)PTR_FUN_8c0c3fec)();
  (*(code *)PTR_FUN_8c0c3ff0)(CONCAT44(*(undefined4 *)(param_2 + 0xb0),param_1),0);
  (*(code *)PTR_FUN_8c0c3ff4)(0,0x4000);
  (*(code *)PTR_FUN_8c0c3ff8)(0,*(undefined4 *)(param_2 + 0xb4));
  if ((((*(int *)(param_2 + 0xe4) == 0) || ((*(uint *)(param_2 + 0xb8) & 0x40000) != 0)) ||
      ((*DAT_8c0c3ffc & 4) != 0)) || ((*DAT_8c0c4000 & 3) != 0)) {
    bVar1 = false;
  }
  else {
    bVar1 = true;
  }
  if (bVar1) {
    *(uint *)(param_2 + 0x220) = *(uint *)(param_2 + 0x220) | 0x10;
  }
  else {
    *(uint *)(param_2 + 0x220) = *(uint *)(param_2 + 0x220) & 0xffffffef;
  }
  puVar8 = PTR_FUN_8c0c413c;
  uVar3 = *(uint *)(param_2 + 0x220) & 0x30;
  *(uint *)(param_2 + 0x6d0) = *(uint *)(param_2 + 0x6d0) & 0xffffffcf | uVar3;
  *(uint *)(param_2 + 0x6a0) = *(uint *)(param_2 + 0x6a0) & 0xffffffcf | uVar3;
  (*(code *)puVar8)(*(undefined4 *)(param_2 + 0x184));
  (*(code *)PTR_FUN_8c0c4140)
            (*(undefined4 *)(param_2 + 0x164),param_2 + 0x208,param_2 + 0xc88,param_2 + 0x858);
  if ((*(uint *)(param_2 + 0xb8) & 0x40000) != 0) {
    (*(code *)PTR_FUN_8c0c413c)(*(undefined4 *)(param_2 + 400));
    (*(code *)PTR_FUN_8c0c4144)(*(undefined4 *)(param_2 + 0x170),param_2 + 0x6b8);
    (*(code *)PTR_FUN_8c0c413c)(*(undefined4 *)(param_2 + 0x194));
    (*(code *)PTR_FUN_8c0c4148)(*(undefined4 *)(param_2 + 0x174),param_2 + 0x208,0,param_2 + 0xaa4);
    (*(code *)PTR_FUN_8c0c413c)(*(undefined4 *)(param_2 + 0x18c));
    iVar5 = param_2 + 0x1208;
    iVar6 = 5;
    do {
      (*(code *)PTR_FUN_8c0c414c)(iVar5,*(undefined4 *)(param_2 + 0x16c));
      iVar6 = iVar6 + -1;
      iVar5 = iVar5 + 0x6d4;
    } while (0 < iVar6);
  }
  pfVar7 = (float *)(param_2 + 0xc68);
  fVar12 = DAT_8c0c4158;
  if ((*DAT_8c0c4150 & 1) == 0) {
    fVar12 = 1.0;
  }
  iVar5 = 2;
  puVar8 = PTR_DAT_8c0c4154;
  do {
    *(float *)(puVar8 + 0x18) = pfVar7[2] * fVar12;
    fVar10 = *(float *)(puVar8 + 0x18);
    if (fVar10 < 0.0) {
      fVar10 = -fVar10;
    }
    if (DAT_8c0c43e4 < fVar10) {
      (*(code *)PTR_FUN_8c0c43e8)(auStack_60,(int)*pfVar7,(int)pfVar7[1],0);
      pfVar4 = pfVar7 + 3;
      *(float *)(puVar8 + 0xc) = fStack_58 * *pfVar4 * fVar12;
      *(float *)(puVar8 + 0x10) = fStack_48 * *pfVar4 * fVar12;
      puVar2 = PTR_FUN_8c0c43ec;
      *(float *)(puVar8 + 0x14) = fStack_38 * *pfVar4 * fVar12;
      (*(code *)puVar2)(puVar8,0);
    }
    iVar5 = iVar5 + -1;
    puVar8 = puVar8 + 0x24;
    pfVar7 = pfVar7 + 4;
  } while (0 < iVar5);
  (*(code *)PTR_FUN_8c0c43f0)(*(undefined4 *)(param_2 + 0x188));
  iVar5 = param_2 + 0x1108;
  iVar6 = param_2 + 0xf88;
  (*(code *)PTR_FUN_8c0c43f4)(auStack_a0,param_2 + 0xc88);
  (*(code *)PTR_FUN_8c0c43f4)(auStack_70,param_2 + 0xe78,4);
  iVar9 = 6;
  do {
    (*(code *)PTR_FUN_8c0c43f8)(0,auStack_a0);
    (*(code *)PTR_FUN_8c0c43fc)(iVar5,*(undefined4 *)(param_2 + 0x168),param_2 + 0x688,iVar6);
    iVar9 = iVar9 + -1;
    iVar5 = iVar5 + 0x24;
    iVar6 = iVar6 + 0x40;
  } while (0 < iVar9);
  (*(code *)PTR_FUN_8c0c4400)(0x2000);
  (*(code *)PTR_FUN_8c0c4404)(2);
  (*(code *)PTR_FUN_8c0c43f0)(*(undefined4 *)(param_2 + 0x198));
  (*(code *)PTR_FUN_8c0c4408)(4);
  (*(code *)PTR_FUN_8c0c440c)(1);
  iVar5 = param_2 + 0x11e0;
  iVar6 = param_2 + 0xe88;
  iVar9 = 2;
  do {
    (*(code *)PTR_FUN_8c0c43f8)(0,iVar6);
    (*(code *)PTR_FUN_8c0c4410)();
    (*(code *)PTR_FUN_8c0c4414)(iVar5,iVar6);
    iVar9 = iVar9 + -1;
    iVar5 = iVar5 + 0x14;
    iVar6 = iVar6 + 0x40;
  } while (0 < iVar9);
  (*(code *)PTR_FUN_8c0c4418)();
  (*(code *)PTR_FUN_8c0c4420)(*DAT_8c0c441c);
  iVar5 = (*DAT_8c0c4424 & 0x1f) - 0xf;
  if (iVar5 < 0) {
    iVar5 = -iVar5;
  }
  iVar9 = 6;
  iVar6 = param_2 + 0xcc8;
  puVar8 = PTR_DAT_8c0c4428;
  do {
    (*(code *)PTR_FUN_8c0c43f8)(0,iVar6);
    (*(code *)PTR_FUN_8c0c442c)(puVar8);
    (*(code *)PTR_FUN_8c0c4410)();
    (*(code *)PTR_FUN_8c0c4438)(PTR_DAT_8c0c4434,((0x10 - iVar5) * 8 + 0x1f) * 0x1000000 | 0xffc840)
    ;
    iVar9 = iVar9 + -1;
    iVar6 = iVar6 + 0x40;
    puVar8 = puVar8 + 0xc;
  } while (0 < iVar9);
  (*(code *)PTR_FUN_8c0c443c)();
  (*(code *)PTR_FUN_8c0c4440)();
  if (((*(uint *)(param_2 + 0xb8) & 2) == 0) || ((*DAT_8c0c4444 & 4) == 0)) {
    uVar13 = *(undefined4 *)(param_2 + 0xcac);
    fVar12 = (float)(*(code *)PTR_FUN_8c0c4448)();
    fVar12 = fVar12 * DAT_8c0c444c;
    iVar5 = (*(code *)PTR_FUN_8c0c4450)(*(undefined4 *)(param_2 + 0xc64),(int)fVar12);
    *(int *)(param_2 + 0xc64) = (int)fVar12;
    fVar10 = ABS((float)iVar5);
    fVar11 = (float)(int)(*(float *)(param_2 + 0x104) * DAT_8c0c4454);
    fVar12 = fVar10;
    if (fVar11 < fVar10) {
      fVar12 = fVar11;
    }
    fVar10 = (fVar10 - (float)(int)fVar12) / DAT_8c0c4478 + *(float *)(param_2 + 0x104);
    fVar12 = fVar10;
    if (fVar10 < DAT_8c0c447c) {
      fVar12 = DAT_8c0c447c;
    }
    uVar14 = CONCAT44(DAT_8c0c4490,uVar13);
    if ((fVar12 <= DAT_8c0c4490) && (uVar14 = CONCAT44(DAT_8c0c44a0,uVar13), DAT_8c0c44a0 <= fVar10)
       ) {
      uVar14 = CONCAT44(fVar10,uVar13);
    }
    (*(code *)PTR_FUN_8c0c4528)
              (uVar14,*(undefined4 *)(param_2 + 0xc60),param_2 + 0xff8,param_2 + 0x10b8,
               param_2 + 0xca8);
  }
  (*(code *)PTR_FUN_8c0c452c)(*(undefined4 *)(param_2 + 0xc60));
  (*(code *)PTR_FUN_8c0c4530)(*(undefined4 *)(param_2 + 0x148));
  (*(code *)PTR_FUN_8c0c4534)(*(undefined4 *)(param_2 + 0x14c));
  (*(code *)PTR_FUN_8c0c4538)(*(undefined4 *)(param_2 + 0xaf8));
  (*(code *)PTR_FUN_8c0c453c)(param_2);
  return;
}

