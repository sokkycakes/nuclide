
/* WARNING: Removing unreachable block (ram,0x8c0c22ae) */
/* WARNING: Removing unreachable block (ram,0x8c0c229a) */
/* WARNING: Removing unreachable block (ram,0x8c0c22a8) */
/* WARNING: Removing unreachable block (ram,0x8c0c22c2) */

undefined4 * FUN_8c0c223c(undefined4 *param_1,int param_2)

{
  undefined *puVar1;
  undefined *puVar2;
  int iVar3;
  undefined4 *puVar4;
  undefined4 *puVar5;
  
  param_1[3] = PTR_DAT_8c0c2334;
  iVar3 = 3;
  *param_1 = 0;
  param_1[1] = param_1;
  puVar1 = PTR_DAT_8c0c2338;
  param_1[2] = param_1;
  puVar2 = PTR_DAT_8c0c233c;
  param_1[3] = puVar1;
  puVar1 = PTR_DAT_8c0c2340;
  param_1[3] = puVar2;
  param_1[4] = param_2;
  param_1[3] = puVar1;
  param_1[0x91] = 0xffffffff;
  puVar5 = param_1 + 5;
  puVar4 = param_1 + 0x4a;
  do {
    puVar5[6] = 1;
    puVar5[7] = puVar4;
    puVar5[0xb] = 0;
    puVar1 = PTR_FUN_8c0c2344;
    puVar5[5] = 0;
    (*(code *)puVar1)(puVar4,0x54);
    iVar3 = iVar3 + -1;
    puVar4[0xd] = *(undefined4 *)(PTR_DAT_8c0c2348 + 0x10);
    puVar5 = puVar5 + 0x17;
    puVar4 = puVar4 + 0x15;
  } while (0 < iVar3);
  param_1[0x8a] = 0;
  param_1[0x8e] = 4;
  param_1[0x90] = 8;
  param_1[0x8f] = 0;
  (*(code *)PTR_FUN_8c0c234c)(param_2,0xf);
  *(uint *)(param_2 + 0xb8) = *(uint *)(param_2 + 0xb8) | 2;
  *(uint *)(param_2 + 0xb8) = *(uint *)(param_2 + 0xb8) | 8;
  (**(code **)(*(int *)(DAT_8c0c2350 + param_2) + 0x28))();
  (*(code *)PTR_FUN_8c0c2354)(param_2,0x71c);
  return param_1;
}

