#include "pd/preview.hpp"
#include <fstream>
#include <iostream>
#include <iomanip>
#include <cmath>

static void matrices(std::ostream& o,const std::vector<pd::Mat4>& v){
    o << '['; bool first=true;
    for(auto& m:v){if(!first)o<<',';first=false;o<<'[';
        for(unsigned j=0;j<16;++j){if(j)o<<',';o<<m[j];}o<<']';}o<<']';
}
int main(int argc,char** argv){try{
    if(argc!=3)throw std::runtime_error("Usage: export_motion <disc> <output.json>");
    pd::Disc disc(argv[1]);pd::Archive archive(disc.read("Player/pc00a","pc00a.alr"));
    pd::View v{archive.bytes};pd::Model model;std::vector<pd::Animation> animations;
    for(unsigned i=0;i<v.u16(16);++i){auto offset=v.u32(32+i*4);
        if(v.u32(offset)==5)animations.push_back(pd::read_animation(archive.bytes,offset));
        if(v.u32(offset)==1){model=pd::parse_model(archive,i);break;}}
    auto skills=pd::read_skills(disc.read("gstorage","gsdata_en.dat"));
    std::ofstream o(argv[2]);o<<std::setprecision(9)<<"{\"parents\":[";
    for(unsigned i=0;i<model.bones.size();++i){if(i)o<<',';o<<model.bones[i].parent;}
    o<<"],\"bind\":";matrices(o,pd::pose(model,{},0));o<<",\"clips\":[";bool first=true;unsigned count=0;
    for(auto& s:skills){if(s.name!="Psycho Knife"&&s.name!="Psycho Blade")continue;
        if(!first)o<<',';first=false;++count;auto& a=animations.at(s.motion);float duration=a.front().duration;
        std::cout<<s.index<<" "<<s.name<<" motion "<<s.motion<<" duration "<<duration<<" release "<<s.release<<" recovery "<<s.recovery<<'\n';
        o<<"{\"name\":\""<<s.name<<"\",\"skill\":"<<s.index<<",\"motion\":"<<s.motion<<",\"duration\":"<<duration<<",\"release\":"<<s.release<<",\"recovery\":"<<s.recovery<<",\"frames\":[";
        for(int f=0;f<int(std::ceil(duration));++f){if(f)o<<',';matrices(o,pd::pose(model,a,float(f)));}o<<"]}";
    }o<<"]}";if(count!=2)throw std::runtime_error("Expected exactly Psycho Knife and Psycho Blade");
}catch(const std::exception& e){std::cerr<<e.what()<<'\n';return 1;}}

