
undefined4 FUN_8c0986b8(int param_1)

{
  if (((*(uint *)(param_1 + 0x28) & 1) == 0) && (*(int *)(param_1 + 0x1c) != 0)) {
    *(int *)(param_1 + 0x1c) = *(int *)(param_1 + 0x1c) + -1;
  }
  *(uint *)(param_1 + 0x28) = *(uint *)(param_1 + 0x28) & 0xfffffffe;
  return 1;
}

