import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:css/css.dart';
import 'package:generated_solar_system/planets.dart';
import 'package:three_js_core/three_js_core.dart' as three;
import 'package:three_js_math/three_js_math.dart' as tmath;
import 'package:three_js_core_loaders/three_js_core_loaders.dart';
import 'package:three_js_controls/three_js_controls.dart';
import 'package:three_js_objects/three_js_objects.dart';
import 'package:three_js_webgl_renderer/three_viewer.dart';
import 'package:three_js_simple_loaders/three_js_simple_loaders.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const SolarSystem(),
    );
  }
}

class SolarObjects{
  String name;
  three.Mesh mesh;
  double yRotation;
  double speed;
  double distance;
  double radius;
  double actualAngle;
  late List<SolarObjects> satelites;

  SolarObjects({
    required this.name,
    required this.mesh,
    required this.yRotation,
    required this.speed,
    this.distance = 0,
    this.radius = 0,
    required this.actualAngle,
    List<SolarObjects>? satelites,
  }){
    this.satelites = satelites ?? [];
  }
}

class SolarSystem extends StatefulWidget {
  const SolarSystem({super.key});
  @override
  _SolarSystem createState() => _SolarSystem();
}

class _SolarSystem extends State<SolarSystem> {
  late ThreeJS threeJs;
  LsiThemes theme = LsiThemes.dark;
  late OrbitControls controls;

  @override
  void initState(){
    threeJs = ThreeJS(
      onSetupComplete: (){setState(() {});},
      setup: setup,
    );
    super.initState();
  }
  @override
  void dispose(){
    controls.dispose();
    threeJs.dispose();
    super.dispose();
  }

  final List<SolarObjects> objects = [];
  final List<Map<String,dynamic>> planets = [
    sun,
    mercury,
    venus,
    earth,
    mars,
    jupiter,
    saturn,
    uranus,
    neptune,
    pluto,
  ];

  final double frustumSize = 10; // Adjust this value to "zoom" in or out

  Future<void> setup() async {
    threeJs.scene = three.Scene();

    // https://opengameart.org/content/night-sky-skybox-generator
    threeJs.scene.background = //tmath.Color.fromHex32(0xffffff);
      await CubeTextureLoader()
      .fromAssetList( [
        'assets/xpos.png',
        'assets/xneg.png',
        'assets/ypos.png',
        'assets/yneg.png',
        'assets/zpos.png',
        'assets/zneg.png'
      ]);

    threeJs.camera = three.PerspectiveCamera(45, threeJs.width / threeJs.height, 0.5, 4000);
    final controls = MapControls(threeJs.camera, threeJs.globalKey);
    threeJs.camera.position.setValues(0, 1200, 100);
    threeJs.camera.lookAt(tmath.Vector3(0, 0, 0));

    controls.minDistance = 100;
    controls.maxDistance = 2500;
    controls.update();

    final pointLight = three.PointLight( 0xffffff, 2 );
    threeJs.camera.add( pointLight );
    threeJs.scene.add(threeJs.camera);
    threeJs.camera.lookAt(threeJs.scene.position);
    threeJs.scene.add(three.AmbientLight(0xffffcc,2));

    final texLoader = TextureLoader();
    final cloudTex = await texLoader.fromAsset('assets/cloud.png');

    double tempDist = 0;

    for(var planet in planets){
      final pgen = setupSatelite(planet, cloudTex);

      final double randAngle = math.Random().nextDouble() * math.pi * 2;
      final double xT = math.cos(randAngle) * planet['location']['distance'];
      final double zT = math.sin(randAngle) * planet['location']['distance'];
      pgen.position.setValues(xT, 0, zT);
      
      objects.add(
        SolarObjects(
          name: '', 
          mesh: pgen, 
          yRotation: planet['location']['rotation'], 
          speed: planet['location']['speed'] ?? 0, 
          actualAngle: randAngle,
          radius: tempDist,
          //radius: planet['location']['distance'],
          satelites: setupSatelites(planet),
        )
      );
      
      if(tempDist == 0){
        tempDist = 100.0;
      }
      tempDist += 100.0;
    }

    threeJs.addAnimationEvent((dt) {
      final deltaAngle = math.pi * 2;
      for(int i = 0; i < objects.length; i++){
        objects[i].actualAngle = objects[i].actualAngle + (0.00005 * deltaAngle * objects[i].speed);
        final xT = math.cos(objects[i].actualAngle) * objects[i].radius;
        final zT = math.sin(objects[i].actualAngle) * objects[i].radius;
        objects[i].mesh.position.setValues(xT, 0, zT);
        (objects[i].mesh as PlanetGenerator).rotation.y += objects[i].yRotation*0.01;

        for (int j = 0; j < objects[i].satelites.length; j++) {
          objects[i].satelites[j].mesh.position.x = xT + math.cos(math.pi * 2 * objects[i].satelites[j].actualAngle) * objects[i].satelites[j].distance;
          objects[i].satelites[j].mesh.position.z = zT + math.sin(math.pi * 2 * objects[i].satelites[j].actualAngle) * objects[i].satelites[j].distance;
          objects[i].satelites[j].actualAngle = objects[i].satelites[j].actualAngle - (0.0001 * deltaAngle * objects[i].satelites[j].speed);
        }
      }
    });
  }

  PlanetGenerator setupSatelite(Map<String,dynamic> planet, [three.Texture? cloudTex]) {
    final pgen = PlanetGenerator(
      planetParams: PlanetGeneratorParameters.fromMap(planet['planet']), 
      atmosphere: planet['atmosphere'] != null ? Atmosphere(cloudTexture: cloudTex, atmosphereParams: AtmosphereParameters.fromMap(planet['atmosphere'])) : null
    );
    threeJs.scene.add(pgen);
    return pgen;
  }

  List<SolarObjects> setupSatelites(Map<String,dynamic> planet) {
    if(planet['satelites'] == null) return [];
    final List<SolarObjects> satelites = [];
    for(var satelite in planet['satelites']){
      final pgen = setupSatelite(satelite);
      final obj = SolarObjects(
        name: '', 
        mesh: pgen, 
        yRotation: satelite['location']['rotation'], 
        speed: satelite['location']['speed'] ?? 0, 
        actualAngle: 0,
        radius: 0,//planet['location']['distance'],
        distance: satelite['location']['distance'],
      );
      satelites.add(obj);
    }

    return satelites;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp( 
      theme: CSS.changeTheme(theme),
      debugShowCheckedModeBanner: false,
      home: SafeArea(
        child:Theme(
          data: CSS.changeTheme(theme),
          child: threeJs.build()
        )
      )
    );
  }
}