import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.*;
import ghidra.program.model.listing.*;
import ghidra.program.model.lang.*;
import ghidra.program.model.data.*;
import ghidra.program.model.symbol.SourceType;
import ghidra.program.model.address.*;
import java.nio.file.*;

// Run against a disposable copy of the extracted Senko SP Ghidra project.
public class RecoverWeaponTrail extends GhidraScript {
 public void run() throws Exception {
  currentProgram.setLanguage(getLanguage(new LanguageID("SuperH4:LE:32:senko_scalar")), new CompilerSpecID("default"), true, monitor);
  Path out=Paths.get(getScriptArgs()[0]); Files.createDirectories(out);
  DecompInterface d=new DecompInterface();
  for(long a:new long[]{0x8c042910L,0x8c042920L}) {
   Function f=getFunctionAt(toAddr(a));
   if(f!=null) f.setReturnType(FloatDataType.dataType,SourceType.USER_DEFINED);
  }
  d.openProgram(currentProgram);
  for(int n=1;n<getScriptArgs().length;n++) {
   Address a=toAddr(getScriptArgs()[n]);
   disassemble(a); Function f=getFunctionAt(a); if(f==null) f=createFunction(a,null);
   if(f!=null) {
    DecompileResults r=d.decompileFunction(f,60,monitor);
    if(r.decompileCompleted()) Files.writeString(out.resolve(a+".c"),r.getDecompiledFunction().getC());
   }
   StringBuilder b=new StringBuilder();
   for(Instruction i:currentProgram.getListing().getInstructions(new AddressSet(a,a.add(0x500)),true)) b.append(i.getAddress()+"  "+i+"\n");
   Files.writeString(out.resolve(a+".asm"),b.toString());
   println("RECOVERED "+a);
  }
  d.dispose();
 }
}
