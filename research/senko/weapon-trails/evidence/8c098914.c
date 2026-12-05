
/* WARNING: Removing unreachable block (ram,0x8c09894a) */
/* WARNING: Removing unreachable block (ram,0x8c098926) */
/* WARNING: Removing unreachable block (ram,0x8c09892a) */
/* WARNING: Removing unreachable block (ram,0x8c098934) */
/* WARNING: Removing unreachable block (ram,0x8c098946) */
/* WARNING: Removing unreachable block (ram,0x8c09894c) */

void FUN_8c098914(undefined4 param_1,float param_2,undefined8 param_3,int param_4)

{
  undefined4 uVar1;
  int iVar2;
  uint uVar3;
  int iVar4;
  
  iVar2 = *(int *)(param_4 + 0x10);
  for (uVar3 = *(uint *)(param_4 + 0x24); uVar3 != 0; uVar3 = uVar3 - 1) {
    uVar1 = param_1;
    if ((uVar3 & 1) == 0) {
      uVar1 = (int)((ulonglong)param_3 >> 0x20);
    }
    iVar4 = 2;
    do {
      iVar4 = iVar4 + -1;
      *(undefined4 *)(iVar2 + 0xc) = uVar1;
      iVar2 = iVar2 + 0x18;
    } while (0 < iVar4);
  }
  *(float *)(param_4 + 0x2c) = param_2;
  *(float *)(param_4 + 0x30) = (float)param_3 - param_2;
  return;
}

