
/* WARNING: Removing unreachable block (ram,0x8c0c2dec) */
/* WARNING: Removing unreachable block (ram,0x8c0c2d6a) */
/* WARNING: Removing unreachable block (ram,0x8c0c2d60) */
/* WARNING: Removing unreachable block (ram,0x8c0c2d64) */
/* WARNING: Removing unreachable block (ram,0x8c0c2db6) */
/* WARNING: Removing unreachable block (ram,0x8c0c2dfc) */
/* WARNING: Globals starting with '_' overlap smaller symbols at the same address */

undefined4 * FUN_8c0c2cfc(undefined4 param_1,undefined4 *param_2,int param_3)

{
  undefined *puVar1;
  undefined *puVar2;
  undefined4 *puVar3;
  undefined4 *puVar4;
  int iVar5;
  
  param_2[3] = PTR_DAT_8c0c2e1c;
  *param_2 = 0;
  iVar5 = 2;
  param_2[1] = param_2;
  puVar1 = PTR_DAT_8c0c2e20;
  param_2[2] = param_2;
  puVar2 = PTR_DAT_8c0c2e24;
  param_2[3] = puVar1;
  puVar1 = PTR_DAT_8c0c2e28;
  param_2[3] = puVar2;
  param_2[4] = param_3;
  param_2[3] = puVar1;
  param_2[100] = 0;
  puVar4 = param_2 + 5;
  puVar3 = (undefined4 *)(PTR_DAT_8c0c2e2c + 0x10);
  do {
    *puVar4 = 0x40900;
    puVar4[1] = 0x2c;
    puVar4[6] = 1;
    puVar4[7] = puVar4 + 0x17;
    puVar4[5] = 0;
    iVar5 = iVar5 + -1;
    puVar4[0x24] = *puVar3;
    puVar4 = puVar4 + 0x2c;
  } while (0 < iVar5);
  param_2[0x5d] = 0;
  (*(code *)PTR_FUN_8c0c2e30)(param_3,0xf);
  *(uint *)(param_3 + 0xb8) = *(uint *)(param_3 + 0xb8) | 2;
  *(uint *)(param_3 + 0xb8) = *(uint *)(param_3 + 0xb8) | 4;
  *(uint *)(param_3 + 0xb8) = *(uint *)(param_3 + 0xb8) | 8;
  (**(code **)(*(int *)(DAT_8c0c2e34 + param_3) + 0x28))();
  (**(code **)(*(int *)(DAT_8c0c2e34 + param_3) + 0x54))(CONCAT44(_DAT_8c0c2e38,param_1),0x13,0);
  *(undefined4 *)(param_3 + 0x13c) = 0;
  *(undefined4 *)(param_3 + 0x140) = 0x8000;
  *(undefined4 *)(param_3 + 0x144) = *(undefined4 *)PTR_DAT_8c0c2e3c;
  (*(code *)PTR_FUN_8c0c2e40)(param_3,0x71c);
  *(undefined4 *)(param_3 + 0xe4) = 0xc;
  return param_2;
}

