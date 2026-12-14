BMAP* bmap_scene = NULL;
BMAP* bmap_depth = NULL;
BMAP* bmap_depth_rgb = NULL;

// Auxiliary views have no matching SSR depth capture. Render the original
// surface there using the fixed-function texture pass, without tracing SSR.
MATERIAL* mtlSSRCaptureSurface =
{
    effect = "
        texture entSkin1;
        technique capture_surface
        {
            pass one
            {
                VertexShader = NULL;
                PixelShader = NULL;
                Lighting = False;
                Texture[0] = <entSkin1>;
                ColorOp[0] = SelectArg1;
                ColorArg1[0] = Texture;
                AlphaOp[0] = SelectArg1;
                AlphaArg1[0] = Texture;
                ColorOp[1] = Disable;
            }
        }
    ";
}

function mtl_event_init()
{
    if (render_view != camera)
    {
        // Respect a view override such as mtlDepth in the depth capture.
        if (!render_view.material)
            mtl = mtlSSRCaptureSurface;
        return 0;
    }
    mtl.skin1 = bmap_scene;
    mtl.skin2 = bmap_depth_rgb;
    return 0;
}

MATERIAL* mtlSSRTest =
{
    effect = "ssr_test.fx";
  // effect = "depth_debug.fx";
    event = mtl_event_init;
    flags = AUTORELOAD | ENABLE_RENDER;
}



// Материал для захвата глубины
MATERIAL* mtlDepth =
{
    effect = "depth.fx";
}



// Захват обычного изображения сцены
VIEW* view_scene =
{
    layer = -2;
}

// Захват глубины
VIEW* view_depth =
{
    layer = -1;
}

// Панель обычного изображения
PANEL* pan_scene =
{
    pos_x = 0;
    pos_y = 0;
  //  flags = SHOW;
}

// Панель карты глубины (для отладки)
PANEL* pan_depth =
{
    pos_x = 0;
    pos_y = 0;
  //  flags = SHOW;
}


function init_scene_capture()
{

    wait(1);

 var capture_width = screen_size.x / 2;
    var capture_height = screen_size.y / 2;

    bmap_scene = bmap_createblack(
        capture_width,
        capture_height,
        24
    );

    bmap_depth = bmap_createblack(
        capture_width,
        capture_height,
        24
    );

    bmap_depth_rgb = bmap_createblack(
        capture_width,
        capture_height,
        24
    );

    // Цветной захват
    view_scene.bmap = bmap_scene;
    view_scene.size_x = bmap_width(bmap_scene);
    view_scene.size_y = bmap_height(bmap_scene);

    pan_scene.bmap = bmap_scene;

    // Захват глубины
    view_depth.bmap = bmap_depth;
    view_depth.size_x = bmap_width(bmap_depth);
    view_depth.size_y = bmap_height(bmap_depth);

    view_depth.target1 = bmap_depth_rgb;
    view_depth.material = mtlDepth;

    // Показываем упакованную карту глубины
    pan_depth.bmap = bmap_depth_rgb;
    
    mtlSSRTest.skin1 = bmap_scene;

    mtlSSRTest.skin2 = bmap_depth_rgb;
	set(view_scene, SHOW);
	set(view_depth, SHOW);
	view_scene.genius = camera.genius;
	view_depth.genius = camera.genius;
	
	view_scene.aspect = camera.aspect;
	view_depth.aspect = camera.aspect;
	
	view_scene.arc = camera.arc;
	view_depth.arc = camera.arc;
	
	view_scene.fog_start = camera.fog_start;
	view_depth.fog_start = camera.fog_start;
	
	view_scene.fog_end = camera.fog_end;
	view_depth.fog_end = camera.fog_end;
	
	view_scene.clip_far = camera.clip_far;
	view_depth.clip_far = camera.clip_far;
	
	view_scene.clip_near = camera.clip_near;
	view_depth.clip_near = camera.clip_near;
        
        
    while (1)
    {
        // Синхронизация обеих камер
        
        view_scene.x = camera.x;
        view_depth.x = camera.x;

        view_scene.y = camera.y;
        view_depth.y = camera.y;

        view_scene.z = camera.z;
        view_depth.z = camera.z;

        view_scene.pan = camera.pan;
        view_depth.pan = camera.pan;

        view_scene.tilt = camera.tilt;
        view_depth.tilt = camera.tilt;

        view_scene.roll = camera.roll;
        view_depth.roll = camera.roll;

   

        wait(1);
    }
}