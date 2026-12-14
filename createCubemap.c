

var cuberesolution=128; // set up the resolution of the cube here
var west[3]={180,0,0};
var north[3]={90,0,0};
var east[3]={0,0,0};
var south[3]={-90,0,0};
var down[3]={90,-90,0};
var up[3]={90,90,0};


int nv=2;//view level global encounter 
int FDestroyMe=1; //set 0 to free mem

function mtl_Dynenvmap_init()
{
    ENTITY* cube_owner = my;
    MATERIAL* cube_material = mtl;
    BMAP* lbm = bmap_createblack(cuberesolution*6,cuberesolution,24);
    bmap_to_cubemap(lbm);

    // Every camera renders one fixed face. All six run in the same engine
    // frame, so the panorama has no six-frame rotation or CLIPPED pauses.
    VIEW* cube_views[6];
    VIEW* cv_w;
    VECTOR capture_pos;
    vec_set(capture_pos,cube_owner.x);
    capture_pos.z += 10;
    int face;
    for (face=0; face<6; face++)
    {
        nv += 1;
        cv_w = view_create(nv);
        cube_views[face] = cv_w;
        if (face == 0) cube_owner.skill14 = nv;
        cv_w.size_x = cuberesolution;
        cv_w.size_y = cuberesolution;
        cv_w.aspect = 1;
        cv_w.arc = 90;
        cv_w.genius = cube_owner;
        cv_w.bmap = lbm;
        cv_w.pos_x = cuberesolution * face;
        vec_set(cv_w.x,capture_pos);
        switch (face)
        {
            case 0: vec_set(cv_w.pan,west); break;
            case 1: vec_set(cv_w.pan,north); break;
            case 2: vec_set(cv_w.pan,east); break;
            case 3: vec_set(cv_w.pan,south); break;
            case 4: vec_set(cv_w.pan,down); break;
            case 5: vec_set(cv_w.pan,up); break;
        }
        set(cv_w,SHOW | UNTOUCHABLE | NOLOD);
    }

    cube_material.skin1 = lbm;
    mat_set(cube_material.matrix,matViewInv);
    cube_material.matrix41 = 0;
    cube_material.matrix42 = 0;
    cube_material.matrix43 = 0;

    while (FDestroyMe != 0)
    {
        vec_set(capture_pos,cube_owner.x);
        capture_pos.z += 10;
        for (face=0; face<6; face++)
        {
            cv_w = cube_views[face];
            vec_set(cv_w.x,capture_pos);
        }
        wait(1);
    }

    for (face=0; face<6; face++)
        ptr_remove(cube_views[face]);
    ptr_remove(lbm);
}


function mtl_Stenvmap_init()
{	
	nv=nv+1;
	int lnv;
	lnv=nv;
	my.skill14=nv;
	
	VECTOR* ppos;
	VIEW* cv_w;
	BMAP* lbm;
	lbm = NULL;
	cv_w =NULL;
	lbm = bmap_createblack(cuberesolution*6,cuberesolution,24);
	bmap_to_cubemap(lbm);
	
	cv_w=view_create(nv);
	
	cv_w.size_x=cuberesolution;
	cv_w.size_y=cuberesolution;
	cv_w.aspect = 1;
	cv_w.arc=90;
	set(cv_w,SHOW);
	
	
	cv_w.genius =me;
	
	ppos = vector (my.x,my.y,my.z+10);
	vec_set(cv_w.x,ppos);
	vec_set(cv_w.pan,west);	
	
	cv_w.bmap = lbm;
	
	mtl.skin1 = lbm;	

	
	//	mat_set(mtl.matrix,matViewInv);
	//	mtl.matrix41 = 0;
	//	mtl.matrix42 = 0;
	//	mtl.matrix43 = 0;	
	
	ppos = vector (my.x,my.y,my.z+10);
	
	vec_set(cv_w.x,ppos);
	vec_set(cv_w.pan,west);
	cv_w.pos_x = 0;
	

	wait(1);
	cv_w.pos_x = cuberesolution;
	vec_set(cv_w.pan,north);

	wait(1);
	cv_w.pos_x = cuberesolution*2;
	vec_set(cv_w.pan,east);

	wait(1);
	cv_w.pos_x = cuberesolution*3;
	vec_set(cv_w.pan,south);
	

	wait(1);
	cv_w.pos_x = cuberesolution*4;
	vec_set(cv_w.pan,down);
	

	wait(1);
	cv_w.pos_x = cuberesolution*5;
	vec_set(cv_w.pan,up);
	wait(1);

	
	ptr_remove(cv_w);
}


function AssignEnvMap(ENTITY* AEnt)
{
	MATERIAL* l_DynEnvMap;
	l_DynEnvMap = mtl_create();
	l_DynEnvMap.event = mtl_Dynenvmap_init;	
	l_DynEnvMap.effect = "envmirror.fx";
	AEnt.material = l_DynEnvMap;
	while (FDestroyMe != 0)
	{wait(1);}
	ptr_remove(l_DynEnvMap);
}


MATERIAL* F_SEnvMap =
{
	event = mtl_Stenvmap_init;	
	effect = "envmirror.fx";
}


function AssignStaticEnvMap(ENTITY* AEnt)
{
	MATERIAL* l_SEnvMap;
	l_SEnvMap = mtl_create();
	l_SEnvMap.event = mtl_Stenvmap_init;	
	l_SEnvMap.effect = "envmirror.fx";
	AEnt.material = l_SEnvMap;
	while (FDestroyMe != 0)
	{wait(1);}
	ptr_remove(l_SEnvMap);
}

action mat_S_EnvMap()
{
	AssignStaticEnvMap(me);	
}

action mat_D_EnvMap()
{
	AssignEnvMap(me);	
}


