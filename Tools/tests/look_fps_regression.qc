/* Run before measurement: validate cached network names and actual ribbon output. */
bool lpTestDone, lpCapture, lpCountCRC;
int lpCRC, lpSegment, lpVertex, lpPolygons, lpVertices, lpChecks;
float lpAlpha;
vector lpStart, lpEnd;
void LP_Expect(bool ok,string label){
    if(!ok)error(strcat("LOOK_PERF_FAIL: ",label));
    lpChecks++;
}
__wrap int ourCRC(string name){
    if(lpCountCRC)lpCRC++;
    return prior(name);
}
__wrap void R_BeginPolygon(string material,float flags,float is2d){
    if(!lpCapture){prior(material,flags,is2d);return;}
    lpVertex=0;lpPolygons++;
}
__wrap void R_PolygonVertex(vector p,vector uv,vector rgb,float alpha){
    if(!lpCapture){prior(p,uv,rgb,alpha);return;}
    int knot=lpSegment+((lpVertex==1 || lpVertex==2)?1:0);
    bool edgeB=lpVertex<2;
    float t=(float)knot/21;
    vector expected=vectorLerp(lpStart,lpEnd,t);
    expected=[floor(expected[0]),floor(expected[1]),floor(expected[2])]/255;
    LP_Expect(p==(edgeB?datEdgeB[knot]:datEdgeA[knot]),"quad preserves source diagonal and vertex position");
    LP_Expect(uv==[(edgeB?0.5:0),(1-(float)knot/22)/64],"UV unchanged");
    LP_Expect(rgb==expected && alpha==floor(lpAlpha*(1-t))/255,"quantized color and alpha unchanged");
    lpVertex++;lpVertices++;
}
__wrap void R_EndPolygon(void){
    if(!lpCapture){prior();return;}
    LP_Expect(lpVertex==4,"four vertices preserve both triangles via FTE fan");
    lpSegment++;
}
void LP_Run(void){
    int id=ourCRC("hero_juliet");
    LP_Expect(EntityDef_NameFromNetID(id)=="hero_juliet","known ID resolves");
    lpCountCRC=true;lpCRC=0;
    for(int i=0;i<100;i++)LP_Expect(EntityDef_NameFromNetID(id)=="hero_juliet","repeat ID stable");
    LP_Expect(lpCRC==0,"cache hits avoid checksum scans");
    lpCountCRC=false;
    int unknown=ourCRC("look_perf_late_definition");
    LP_Expect(EntityDef_NameFromNetID(unknown)=="","unknown ID empty");
    lpCountCRC=true;lpCRC=0;
    LP_Expect(EntityDef_NameFromNetID(unknown)=="" && lpCRC==0,"unknown ID cached");
    lpCountCRC=false;
    float f=fopen("look-perf-cache.def",FILE_WRITE);
    fputs(f,"entityDef look_perf_late_definition\n{\n\"spawnclass\" \"ncEntity\"\n}\n");fclose(f);
    EntityDef_ReadFile("data/look-perf-cache.def");
    LP_Expect(EntityDef_NameFromNetID(unknown)=="look_perf_late_definition","new file invalidates cached miss");
    LP_Expect(EntityDef_NameFromNetID(id)=="hero_juliet","old ID survives invalidation");
    DirgeAxeHistory fx=spawn(DirgeAxeHistory);
    for(int i=0;i<8;i++){
        fx.a[i]=[(float)i*7,sin(i)*10,(float)i*i];
        fx.b[i]=fx.a[i]+[3,7,2];
    }
    for(int run=0;run<3;run++){
        lpAlpha=DirgeAxeTrail_Alpha(run*8);
        lpStart=run==1?[160,0,0]:[128,64,40];lpEnd=run==1?[64,0,0]:[64,12,128];
        lpSegment=lpPolygons=lpVertices=0;lpCapture=true;
        DirgeAxeTrail_DrawTinted(fx,run*8,run==2,lpStart,lpEnd);
        lpCapture=false;
        LP_Expect(lpPolygons==21 && lpVertices==84,"same 42 triangles with half the polygon submissions");
    }
    remove(fx);
    print(sprintf("LOOK_PERF_PASS: %i checks\n",lpChecks));
}
__wrap void CSQC_UpdateView(float w,float h,float focus){
    prior(w,h,focus);
    if(!lpTestDone && cltime>2){lpTestDone=true;LP_Run();}
}
