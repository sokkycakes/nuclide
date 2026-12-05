// Extract the original Double Lasers effect textures using the recovered PD readers.
#include "pd/preview.hpp"
#include <fstream>
#include <iostream>
int main(int argc,char** argv) {
 if(argc!=3)return 2;
 std::filesystem::path out(argv[2]);std::filesystem::create_directories(out);
 std::ifstream input(argv[1],std::ios::binary);pd::Bytes bytes((std::istreambuf_iterator<char>(input)),std::istreambuf_iterator<char>());
 {pd::Archive archive(std::move(bytes));
  auto groups=pd::read_effect_groups(archive.bytes);
  for(unsigned g=0;g<groups.size();++g){std::cout<<"GROUP "<<g<<":";for(auto id:groups[g].resources){std::cout<<" "<<id;auto model=pd::parse_model(archive,id);for(auto& mat:model.materials)std::cout<<" ["<<pd::decode_name(mat.shader)<<" tex="<<pd::View{mat.record}.u16(24)<<"]";}std::cout<<"\n";}
  for(unsigned i=0;i<archive.textures.size();++i){auto image=pd::decode_texture(archive,i);std::cout<<"TEX "<<i<<" "<<archive.textures[i].name<<" "<<image.width<<"x"<<image.height<<"\n";
   std::ofstream f(out/("pd_double_laser_"+std::to_string(i)+".tga"),std::ios::binary);unsigned char h[18]={};h[2]=2;h[12]=image.width&255;h[13]=image.width>>8;h[14]=image.height&255;h[15]=image.height>>8;h[16]=32;h[17]=0x28;f.write((char*)h,18);
   for(size_t j=0;j<image.rgba.size();j+=4){unsigned char pixel[]={image.rgba[j+2],image.rgba[j+1],image.rgba[j],image.rgba[j+3]};f.write((char*)pixel,4);}
  }
 }
}
