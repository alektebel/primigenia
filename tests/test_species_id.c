/* A208 species-id: per-species social tables hold every species up to the capacity (no 64-bit shift past species 7), the lasting
 * species key is the lore slug, cousin export keys never collide with species, and slugs round-trip a snapshot and the export.
 * Run by `make species-id-test` (part of `make test`), also under UBSan and ASan. */
#include "cpore/world.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static CpStageWorld w,v;
static void reset(int sp){
    CpStageSetup s;cp_stage_setup_default(&s,19);s.terrain=CP_STAGE_FLAT;s.n=1;s.start_clock=4000;
    s.wild[0]=(CpStageSpawn){.x=2,.home_x=2,.species=sp<CP_STAGE_SPECIES_DEFINED?sp:0,.bot=-1,.profile=CP_STAGE_SPECIES[sp<CP_STAGE_SPECIES_DEFINED?sp:0].profile};
    assert(!cp_stage_reset(&w,&s));
    w.wild[0].species=sp;   /* spawning 8..11 is refused until their rows exist: poke the live creature to exercise the tables */
    w.debug_flags=CP_STAGE_FLAG_AI_OFF;
}
static void step(int n){for(int i=0;i<n;i++)cp_stage_step(&w,NULL);}
static int has_slug_file(const char *slug){
    char path[160],*buf;snprintf(path,sizeof path,"lore/creatures/%s.json",slug);
    FILE *f=fopen(path,"rb");if(!f)return 0;
    buf=malloc(4096);size_t n=fread(buf,1,4095,f);buf[n]=0;fclose(f);
    char want[96];snprintf(want,sizeof want,"\"id\": \"%s\"",slug);
    int ok=strstr(buf,want)!=NULL;free(buf);return ok;
}
int main(void){
    assert(CP_SOC_SPECIES==CP_STAGE_SPECIES_COUNT&&CP_SOC_SPECIES>=9);
    /* 1. every species index up to the capacity takes a song, a skill and a gift preference without touching its neighbours */
    for(int sp=0;sp<CP_SOC_SPECIES;sp++){
        reset(sp);
        w.social.c[0].mood=10;
        cp_stage_social_song_trust(&w,0,1);
        assert(cp_stage_social_pref(&w,sp,CP_SOC_SING)!=0);
        w.social.items[CP_ITEM_BONE]=1;
        CpStageInput a={.verb=CP_STAGE_GIFT,.target=1,.move=CP_ITEM_BONE};
        if(!cp_stage_order(&w,&a))step(100);
        for(int other=0;other<CP_SOC_SPECIES;other++){
            if(other==sp)continue;
            for(int k=0;k<8;k++)assert(cp_stage_social_pref(&w,other,k)==0);
        }
        assert(cp_stage_social_pref(&w,sp,CP_SOC_SING)!=0);
        for(int k=0;k<8;k++){int p=cp_stage_social_pref(&w,sp,k);assert(p>=-1&&p<=1);}
        assert(w.social.liked[sp]==(w.social.liked[sp]&w.social.tested[sp]));
    }
    /* out-of-range queries are refused, not read */
    assert(cp_stage_social_pref(&w,-1,0)==0&&cp_stage_social_pref(&w,CP_SOC_SPECIES,0)==0&&cp_stage_social_pref(&w,0,8)==0&&cp_stage_social_pref(&w,0,-1)==0);
    /* species 8..11 world hash is deterministic and distinct from an untouched one */
    reset(9);cp_stage_social_song_trust(&w,0,1);uint64_t h9=cp_stage_hash(&w);reset(9);assert(cp_stage_hash(&w)!=h9);
    /* 2. the slug table: unique, matches the lore file id, round-trips both ways */
    for(int sp=0;sp<CP_STAGE_SPECIES_DEFINED;sp++){
        const char *slug=cp_stage_species_slug(sp);assert(slug&&*slug);
        assert(cp_stage_species_by_slug(slug)==sp);
        assert(has_slug_file(slug));
        for(int o=0;o<sp;o++)assert(strcmp(slug,cp_stage_species_slug(o)));
    }
    for(int sp=CP_STAGE_SPECIES_DEFINED;sp<CP_STAGE_SPECIES_COUNT;sp++)assert(!cp_stage_species_slug(sp));
    assert(!cp_stage_species_slug(-1)&&!cp_stage_species_slug(CP_STAGE_SPECIES_COUNT)&&cp_stage_species_by_slug("nope")==-1&&cp_stage_species_by_slug(NULL)==-1);
    /* 3. lineage export: a species manifest with slugs; cousins carry "cousin:<gen>" and no numeric id in the species range */
    {CpStageSetup s;cp_stage_setup_default(&s,42);s.terrain=CP_STAGE_FLAT;s.n=0;assert(!cp_stage_reset(&w,&s));
     CpLineageForm f={0};f.profile=s.player;strcpy(f.body,"{\"schema\":\"cpore.creature/4\",\"parts\":[]}");strcpy(f.name,"Test");f.parts[1]=2;
     assert(!cp_stage_lineage_form(&w,&f,0));
     w.social.resolution[0]=CP_RES_ALLY;w.social.first_met[0]=77;w.social.species_seen|=1u;
     CpLineageForm next=f;next.parts[1]=1;next.parts[2]=1;
     for(int e=0;e<3;e++){CpLineageForm nx=next;nx.parts[1]=(uint8_t)(1+e);assert(!cp_stage_evolve(&w,&nx));for(int t=0;t<20;t++)cp_stage_step(&w,NULL);}
     char *json=malloc(400000);assert(cp_stage_lineage_export(&w,json,400000)>0);
     for(int sp=0;sp<CP_STAGE_SPECIES_DEFINED;sp++){
         char want[96];snprintf(want,sizeof want,"{\"index\":%d,\"slug\":\"%s\"",sp,cp_stage_species_slug(sp));assert(strstr(json,want));
     }
     assert(strstr(json,"\"befriended\":true"));
     assert(!strstr(json,"\"species_id\""));
     for(unsigned g=1;g<=w.ancestry.count;g++){char want[48];snprintf(want,sizeof want,"\"species_key\":\"cousin:%u\"",g);assert(strstr(json,want));}
     /* no cousin key can equal a species slug, and the manifest does not list cousins */
     assert(!strstr(json,"\"slug\":\"cousin"));
     /* 4. slugs survive a snapshot and reload: same manifest bytes from the restored world */
     size_t n=cp_stage_snapshot_size();unsigned char *snap=malloc(n);assert(cp_stage_snapshot(&w,snap,n)>0);
     assert(!cp_stage_restore(&v,snap,n,NULL));assert(cp_stage_hash(&v)==cp_stage_hash(&w));
     char *json2=malloc(400000);assert(cp_stage_lineage_export(&v,json2,400000)>0);assert(!strcmp(json,json2));
     const char *m=strstr(json2,"\"species\":[");assert(m);
     for(int sp=0;sp<CP_STAGE_SPECIES_DEFINED;sp++){const char *e=strstr(m,"\"slug\":\"");assert(e);char slug[48];int i=0;e+=8;while(*e!='"'&&i<47)slug[i++]=*e++;slug[i]=0;assert(!strcmp(slug,cp_stage_species_slug(sp)));assert(cp_stage_species_by_slug(slug)==sp);m=e;}
     free(snap);free(json);free(json2);}
    /* preferences of a species 9 world survive snapshot and reload too */
    reset(9);cp_stage_social_song_trust(&w,0,1);
    {size_t n=cp_stage_snapshot_size();unsigned char *snap=malloc(n);assert(cp_stage_snapshot(&w,snap,n)>0);assert(!cp_stage_restore(&v,snap,n,NULL));
     assert(cp_stage_social_pref(&v,9,CP_SOC_SING)==cp_stage_social_pref(&w,9,CP_SOC_SING)&&cp_stage_social_pref(&v,9,CP_SOC_SING)!=0);free(snap);}
    puts("PASS species-id");return 0;
}
