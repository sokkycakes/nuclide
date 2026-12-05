
void FUN_8c0b6ae4(int param_1)

{
  *DAT_8c0b6b58 = '\x01' - (param_1 == 0);
  if (param_1 == 1) {
    (*(code *)PTR_FUN_8c0b6b5c)(0,8);
    (*(code *)PTR_FUN_8c0b6b5c)(1,6);
  }
  else if (param_1 == 2) {
    (*(code *)PTR_FUN_8c0b6b5c)(0,8);
    (*(code *)PTR_FUN_8c0b6b5c)(1,10);
  }
  else if (param_1 == 3) {
    (*(code *)PTR_FUN_8c0b6b5c)(0,5);
    (*(code *)PTR_FUN_8c0b6b5c)(1,7);
  }
  else if (param_1 == 4) {
    (*(code *)PTR_FUN_8c0b6b5c)(0,0xb);
    (*(code *)PTR_FUN_8c0b6b5c)(1,9);
  }
  return;
}

