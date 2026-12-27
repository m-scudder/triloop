/* Athevia: one training week as a route along a coast, just before sunrise.
   Land and bays alternate along z, so the route really does run, swim, ride, run, swim, ride, rest. */
window.AtheviaScene = function (canvas, onFrame) {
  const T = THREE, calm = matchMedia('(prefers-reduced-motion:reduce)').matches;
  const gl = new T.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
  gl.outputColorSpace = T.LinearSRGBColorSpace; gl.toneMapping = T.NoToneMapping;
  const scene = new T.Scene(), cam = new T.PerspectiveCamera(38, 1, .1, 400), V = (x, y, z) => new T.Vector3(x, y, z);
  const cl = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v)), ss = (a, b, v) => { v = cl((v - a) / (b - a)); return v * v * (3 - 2 * v) }, mix = (a, b, t) => a + (b - a) * t;

  /* ---- the ground ---- */
  const h2 = (x, y) => { const s = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return s - Math.floor(s) };
  const n2 = (x, y) => { const i = Math.floor(x), j = Math.floor(y), f = x - i, g = y - j, u = f * f * (3 - 2 * f), w = g * g * (3 - 2 * g); return mix(mix(h2(i, j), h2(i + 1, j), u), mix(h2(i, j + 1), h2(i + 1, j + 1), u), w) };
  const fbm = (x, y) => { let a = .5, s = 0; for (let k = 0; k < 5; k++) { s += a * n2(x, y); x = x * 2.03 + 7.1; y = y * 2.03 + 3.7; a *= .5 } return s };
  const K = 2 * Math.PI / 33;
  const shore = (x, z) => x + 2 - 9 * Math.cos(K * (z + .5)) + 2.2 * (n2(x * .16, z * .16) - .5);
  const H = (x, z) => {
    const c = shore(x, z), l = ss(-1.5, 9, c), up = ss(4, 46, x + Math.max(0, -z - 30) * .5), r = 1 - Math.abs(fbm(x * .045 + 3, z * .045) * 2 - 1);
    return -1.4 + l * (1.9 + 1.5 * fbm(x * .16, z * .16)) + ss(2, 22, c) * (r * r * (4 + 17 * up) + up * 5);
  };
  const G = { uSun: { value: V(-.06, .075, -1).normalize() }, uDawn: { value: 0 }, uT: { value: 0 } };
  const common = `uniform vec3 uSun;uniform float uDawn,uT;
   float h(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
   vec3 sky(vec3 d){float y=max(d.y,0.);vec3 top=mix(vec3(.026,.038,.092),vec3(.10,.17,.34),uDawn),mid=mix(vec3(.085,.105,.215),vec3(.44,.42,.52),uDawn),low=mix(vec3(.42,.27,.24),vec3(.98,.70,.42),uDawn);
    float s=max(dot(normalize(vec3(d.x,0.,d.z)),normalize(vec3(uSun.x,0.,uSun.z))),0.);
    vec3 c=mix(mid,top,smoothstep(.02,.42,y));c=mix(c,low,exp(-y*(15.-5.*uDawn))*(.18+.82*pow(s,5.)));
    float a=max(dot(d,uSun),0.);c+=vec3(1.,.66,.36)*(pow(a,60.)*.22+pow(a,700.)*.55)*(.45+uDawn);return c;}
   vec3 haze(vec3 c,vec3 p,vec3 e){vec3 d=p-e;float k=1.-exp(-pow(length(d)*.0115,1.7));vec3 q=normalize(d);q.y=abs(q.y)*.2+.012;return mix(c,sky(q),k);}
   vec3 fin(vec3 c,vec2 f){float m=max(c.r,max(c.g,c.b));if(m>.86){float k=.86+.14*(1.-exp(-(m-.86)*2.2));c=mix(c/m,vec3(1.,.95,.84),1.-exp(-(m-.86)*.9))*k;}return c+(h(f+fract(uT))-.5)/160.;}`;
  const mat = (o) => new T.ShaderMaterial(Object.assign({ uniforms: Object.assign({}, G, o.u || {}), extensions: { derivatives: true } }, (delete o.u, o)));

  const skyM = new T.Mesh(new T.SphereGeometry(300, 32, 24), mat({ side: T.BackSide, depthWrite: false, vertexShader: 'varying vec3 d;void main(){d=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: common + `varying vec3 d;void main(){vec3 q=normalize(d);vec3 c=sky(q);float disc=smoothstep(.99958,.9998,dot(q,uSun));c=mix(c,vec3(2.6,2.2,1.6),disc*(.62+.38*uDawn));
     vec2 g=vec2(atan(q.x,q.z)*170.,q.y*190.);vec2 id=floor(g);float r=h(id);if(r>.985){vec2 o=fract(g)-.5;c+=smoothstep(.2,.0,length(o))*(r-.985)*46.*(1.-uDawn)*smoothstep(.1,.4,q.y);}gl_FragColor=vec4(fin(c,gl_FragCoord.xy),1.);}` }));
  skyM.renderOrder = -2; scene.add(skyM);

  const small = innerWidth < 800, tg = new T.PlaneGeometry(190, 190, small ? 190 : 300, small ? 190 : 300); tg.rotateX(-Math.PI / 2); tg.translate(42, 0, -58);
  { const p = tg.attributes.position; for (let i = 0; i < p.count; i++) p.setY(i, H(p.getX(i), p.getZ(i))); tg.computeVertexNormals() }
  const land = new T.Mesh(tg, mat({ vertexShader: 'varying vec3 p,n;void main(){p=position;n=normal;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: common + `varying vec3 p,n;void main(){vec3 N=normalize(n),E=normalize(cameraPosition-p);float up=N.y,lit=max(dot(N,normalize(uSun+vec3(0.,.22,0.))),0.),rim=pow(1.-max(dot(N,E),0.),3.);
     vec3 a=mix(vec3(.030,.040,.080),vec3(.11,.13,.19),uDawn),b=mix(vec3(.075,.095,.170),vec3(.23,.24,.28),uDawn);vec3 c=mix(a,b,smoothstep(.55,1.,up));
     c+=mix(vec3(.55,.33,.23),vec3(1.05,.66,.36),uDawn)*min(lit*lit*.8,.26);c+=min(sky(vec3(E.x*-1.,.12,E.z*-1.)),vec3(.62,.5,.42))*rim*.24;
     float k=p.y*1.5,w=fwidth(k),l=1.-smoothstep(0.,1.3,abs(fract(k-.5)-.5)/w);float far=1.-smoothstep(20.,95.,length(p-cameraPosition));c+=vec3(.89,.77,.56)*l*.17*far*step(.12,p.y)*(1.-uDawn*.5);
     float foam=smoothstep(.34,.02,abs(p.y-.05));c+=vec3(.5,.6,.75)*foam*.12;
     gl_FragColor=vec4(fin(haze(c,p,cameraPosition),gl_FragCoord.xy),1.);}` }));
  scene.add(land);

  const wg = new T.PlaneGeometry(600, 600); wg.rotateX(-Math.PI / 2);
  scene.add(new T.Mesh(wg, mat({ vertexShader: 'varying vec3 p;void main(){vec4 w=modelMatrix*vec4(position,1.);p=w.xyz;gl_Position=projectionMatrix*viewMatrix*w;}',
    fragmentShader: common + `varying vec3 p;float vn(vec2 q){vec2 i=floor(q),f=fract(q);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
     float wv(vec2 q){float t=uT*.55;return vn(q*.55+vec2(t*.5,t))*.55+vn(q*1.35+vec2(-t,t*.7))*.28+vn(q*3.3+vec2(t*1.3,-t))*.12;}
     void main(){float D=length(p-cameraPosition),e=.06+D*.004;vec2 q=p.xz;float a=wv(q);vec3 N=normalize(vec3((a-wv(q+vec2(e,0.)))/e*.24,1.,(a-wv(q+vec2(0.,e)))/e*.24));N=normalize(mix(N,vec3(0.,1.,0.),smoothstep(25.,170.,D)*.82));
     vec3 I=normalize(p-cameraPosition),R=reflect(I,N);R.y=abs(R.y);float f=.03+.97*pow(1.-max(dot(-I,N),0.),5.);
     vec3 c=mix(mix(vec3(.018,.034,.078),vec3(.05,.12,.22),uDawn),sky(R),clamp(f*1.1+.10,0.,1.));float g=max(dot(R,uSun),0.);c+=vec3(1.,.70,.42)*(pow(g,240.)*1.5+pow(g,36.)*.13)*(.55+uDawn*.7);
     gl_FragColor=vec4(fin(haze(c,p,cameraPosition),gl_FragCoord.xy),1.);}` })));

  /* ---- the route: seven days, seven stretches ---- */
  const Z0 = 16, SEG = 11, days = 7, pts = [];
  for (let i = 0; i <= 420; i++) { const u = i / 420, z = Z0 - u * SEG * days, x = 2.5 + 1.5 * Math.sin(u * 19) + 9 * ss(.86, 1, u); pts.push(V(x, 0, z)) }
  for (const p of pts) { let m = 0, c = 0; for (let k = -2; k <= 2; k++) { m += Math.max(.04, H(p.x, p.z + k * .35)); c++ } p.y = m / c + .16 }
  const curve = new T.CatmullRomCurve3(pts), at = u => pts[Math.round(cl(u) * 420)];
  const COL = [0xffa24d, 0x6fb1ff, 0x6fe0ab, 0xffa24d, 0x6fb1ff, 0x6fe0ab, 0xe3c48e].map(c => new T.Color().setHex(c, T.LinearSRGBColorSpace));
  const R = { uC: { value: COL }, uOn: { value: [1, 1, 1, 1, 1, 1, 1] }, uDraw: { value: 0 }, uRun: { value: 0 } };
  const rv = 'varying float u;varying vec3 p,n;void main(){u=uv.x;p=position;n=normal;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}';
  const rf = `uniform vec3 uC[7];uniform float uOn[7];uniform float uDraw,uRun;varying float u;varying vec3 p,n;vec3 col;float on;void pick(){float s=clamp(u*7.,0.,6.999);int k=int(s);for(int i=0;i<7;i++)if(i==k){col=uC[i];on=uOn[i];}}`;
  scene.add(new T.Mesh(new T.TubeGeometry(curve, 700, .085, 8), mat({ u: R, transparent: true, vertexShader: rv, fragmentShader: common + rf + `void main(){pick();if(u>uDraw)discard;float dash=step(.5,fract(u*150.));float a=mix(dash*.42,1.,on);vec3 c=mix(vec3(.55,.58,.70),col*1.05+.12,on);c+=vec3(1.)*exp(-pow((u-uRun)*85.,2.))*.9*on;gl_FragColor=vec4(c,a);}` })));
  scene.add(new T.Mesh(new T.TubeGeometry(curve, 500, .62, 10), mat({ u: R, transparent: true, depthWrite: false, blending: T.AdditiveBlending, vertexShader: rv, fragmentShader: common + rf + `void main(){pick();if(u>uDraw)discard;float f=pow(abs(dot(normalize(n),normalize(cameraPosition-p))),3.2);f*=.30+.75*exp(-pow((u-uRun)*48.,2.));gl_FragColor=vec4(col*f*on*(1.-uDawn*.35),1.);}` })));

  /* ---- a beam of light for each session ---- */
  const bg = new T.PlaneGeometry(1, 1); bg.translate(0, .5, 0);
  const beams = COL.map((c, i) => {
    const b = at((i + .5) / days), u = { uCol: { value: c }, uA: { value: 0 } };
    const m = new T.Mesh(bg, mat({ u, transparent: true, depthWrite: false, side: T.DoubleSide, blending: T.AdditiveBlending, vertexShader: 'varying vec2 q;void main(){q=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}', fragmentShader: common + `uniform vec3 uCol;uniform float uA;varying vec2 q;void main(){float x=abs(q.x-.5)*2.,v=pow(1.-q.y,.75);float core=smoothstep(.09,.0,x),g=exp(-x*x*9.);gl_FragColor=vec4(uCol*(core*.95+g*.34)*v*uA+vec3(1.)*core*.25*v*uA,1.);}` }));
    m.position.copy(b); scene.add(m); return { m, u, b, h: 0, to: 4, a: 1, top: V(0, 0, 0) };
  });

  /* ---- camera: overview, swim, ride, run, the ridge ---- */
  const wide = [[V(-9, 12.5, 32), V(-4.2, 2.6, -16)], [V(-7.5, 1.35, 12), V(3.5, 1.5, -14)], [V(-6, 5.2, -7), V(5, 1.6, -25)], [V(-5, 6, -30), V(9, 5, -60)], [V(-13, 7.5, -36), V(-3, 5.5, -90)]];
  const tall = [[V(-7, 19, 38), V(1.2, 5, -11)], [V(-5, 1.7, 13), V(2.4, 3.4, -14)], [V(-4.5, 6.5, -6), V(3.5, 3, -25)], [V(-4, 7.5, -29), V(7, 7.4, -60)], [V(-10, 8.5, -34), V(-2, 8, -90)]];
  let prog = 0, sm = 0, W = 0, Hh = 0, live = true, last = performance.now(), born = last, key = wide; const P = V(0, 0, 0), L = V(0, 0, 0);
  function size() { const r = canvas.getBoundingClientRect(); W = r.width; Hh = r.height; gl.setPixelRatio(Math.min(devicePixelRatio, W < 800 ? 1.75 : 1.6)); gl.setSize(W, Hh, false); cam.aspect = W / Hh; key = cam.aspect < .95 ? tall : wide; cam.fov = cam.aspect < .95 ? 46 : 38; cam.updateProjectionMatrix() }
  function frame(now) {
    requestAnimationFrame(frame); if (!live && now - born > 4000) { last = now; return } const dt = Math.min(.05, (now - last) / 1000); last = now; const t = (now - born) / 1000;
    if (!calm) G.uT.value += dt; sm = calm ? prog : sm + (prog - sm) * (1 - Math.exp(-dt * 6));
    const k = cl(sm) * (key.length - 1), i = Math.min(key.length - 2, Math.floor(k)), f = ss(0, 1, k - i); P.lerpVectors(key[i][0], key[i + 1][0], f); L.lerpVectors(key[i][1], key[i + 1][1], f);
    P.y = Math.max(P.y, Math.max(0, H(P.x, P.z)) + 1.1); cam.position.copy(P); cam.lookAt(L); skyM.position.copy(P);
    G.uDawn.value = .1 + .9 * ss(.1, 1, sm); G.uSun.value.set(-.06, mix(.05, .115, G.uDawn.value), -1).normalize();
    R.uDraw.value = calm ? 1 : ss(.2, 2.6, t); const r = sm < .04 ? (t * .045) % 1.15 : mix(.12, .97, sm); R.uRun.value = calm ? -9 : R.uRun.value + (r < R.uRun.value - .5 ? r - R.uRun.value : (r - R.uRun.value) * .12);
    beams.forEach((b, j) => { const go = calm ? 1 : ss(.5 + j * .28, 1.5 + j * .28, t), e = calm ? 1 : 1 - Math.exp(-dt * 5); b.h += (b.to - b.h) * e; const on = R.uOn.value[j] += (b.a - R.uOn.value[j]) * e; b.m.scale.set(1.5, Math.max(.01, b.h * go), 1); b.m.rotation.y = Math.atan2(P.x - b.b.x, P.z - b.b.z); b.u.uA.value = (.12 + .88 * on) * go * (1 - .45 * G.uDawn.value); b.top.set(b.b.x, b.b.y + b.h * go, b.b.z).project(cam); b.x = (b.top.x + 1) / 2 * W; b.y = (1 - b.top.y) / 2 * Hh; b.go = go; b.on = b.top.z < 1 });
    gl.render(scene, cam); onFrame && onFrame(beams, sm, W, Hh);
  }
  size(); addEventListener('resize', size); requestAnimationFrame(frame);
  return { scroll: v => { prog = v }, live: v => { live = v }, day: (i, on, h) => { beams[i].a = on ? 1 : 0; beams[i].to = h } };
};
