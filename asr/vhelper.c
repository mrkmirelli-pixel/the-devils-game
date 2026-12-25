// Tiny Vosk front end for The Devil's Game. Loads libvosk at runtime.
// usage: vhelper <libvosk> <modeldir>   then lines on stdin: "<wav path>\t<grammar json or empty>"
// prints one line per request: recognised text (lowercase) or empty.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <dlfcn.h>
typedef void* (*f_model_new)(const char*);
typedef void* (*f_rec_new)(void*, float);
typedef void* (*f_rec_new_grm)(void*, float, const char*);
typedef int (*f_accept)(void*, const char*, int);
typedef const char* (*f_final)(void*);
typedef void (*f_free)(void*);
typedef void (*f_log)(int);
static void emit_text(const char* js){
  const char* k=strstr(js,"\"text\""); if(!k){printf("\n");fflush(stdout);return;}
  k=strchr(k+6,'"'); if(!k){printf("\n");fflush(stdout);return;} k++;
  const char* e=strchr(k,'"'); if(!e)e=k+strlen(k);
  fwrite(k,1,e-k,stdout); printf("\n"); fflush(stdout);
}
int main(int argc,char**argv){
  if(argc<3){fprintf(stderr,"usage\n");return 2;}
  void* h=dlopen(argv[1],RTLD_NOW|RTLD_LOCAL); if(!h){fprintf(stderr,"dlopen: %s\n",dlerror());printf("ERR\n");fflush(stdout);return 3;}
  f_log lg=(f_log)dlsym(h,"vosk_set_log_level"); if(lg)lg(-1);
  f_model_new mn=(f_model_new)dlsym(h,"vosk_model_new");
  f_rec_new rn=(f_rec_new)dlsym(h,"vosk_recognizer_new");
  f_rec_new_grm rg=(f_rec_new_grm)dlsym(h,"vosk_recognizer_new_grm");
  f_accept ac=(f_accept)dlsym(h,"vosk_recognizer_accept_waveform");
  f_final fr=(f_final)dlsym(h,"vosk_recognizer_final_result");
  f_free rf=(f_free)dlsym(h,"vosk_recognizer_free");
  if(!mn||!rn||!ac||!fr||!rf){printf("ERR\n");fflush(stdout);return 4;}
  void* model=mn(argv[2]); if(!model){printf("ERR\n");fflush(stdout);return 5;}
  printf("READY\n"); fflush(stdout);
  static char line[65536];
  while(fgets(line,sizeof line,stdin)){
    size_t n=strlen(line); while(n&&(line[n-1]=='\n'||line[n-1]=='\r'))line[--n]=0;
    if(!strcmp(line,"QUIT"))break;
    char* tab=strchr(line,'\t'); const char* grm=NULL; if(tab){*tab=0; if(tab[1])grm=tab+1;}
    FILE* f=fopen(line,"rb"); if(!f){printf("\n");fflush(stdout);continue;}
    fseek(f,0,SEEK_END); long sz=ftell(f); fseek(f,0,SEEK_SET);
    char* buf=malloc(sz>0?sz:1); size_t got=fread(buf,1,sz,f); fclose(f);
    // find "data" chunk
    long off=12, dlen=0, dstart=-1; int rate=16000;
    while(off+8<= (long)got){ long cl=(unsigned char)buf[off+4]|((unsigned char)buf[off+5]<<8)|((unsigned char)buf[off+6]<<16)|((long)(unsigned char)buf[off+7]<<24);
      if(!memcmp(buf+off,"fmt ",4)) rate=(unsigned char)buf[off+12]|((unsigned char)buf[off+13]<<8)|((unsigned char)buf[off+14]<<16);
      if(!memcmp(buf+off,"data",4)){dstart=off+8; dlen=cl; break;}
      off+=8+cl+(cl&1);}
    if(dstart<0){printf("\n");fflush(stdout);free(buf);continue;}
    if(dstart+dlen>(long)got)dlen=got-dstart;
    void* rec= (grm&&rg)? rg(model,(float)rate,grm) : rn(model,(float)rate);
    if(!rec){printf("\n");fflush(stdout);free(buf);continue;}
    for(long p=0;p<dlen;p+=8000){int c=(int)((dlen-p)<8000?(dlen-p):8000); ac(rec,buf+dstart+p,c);}
    emit_text(fr(rec)); rf(rec); free(buf);
  }
  return 0;
}
