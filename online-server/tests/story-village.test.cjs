const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const load = require('./helpers/load-gml.cjs');

const read = file => fs.readFileSync(path.resolve(__dirname, '../..', file), 'utf8');
const story = 'scripts/scr_historia/scr_historia.gml';
const stages = read(story).match(/enum EtapaVila\s*\{([^}]*)\}/)[1].split(',').map(s => s.trim());
const saved = new Map();
let pressed = '', destination, bellCount = 0;
const ctx = vm.createContext({
  EtapaVila: Object.fromEntries(stages.map((s, i) => [s, i])),
  global: {}, sprite_get_name: s => s, spr_carta_esqueleto: 'spr_carta_esqueleto',
  snd_sino_vila: 'sino', audio_play_sound(sound) { assert.equal(sound,'sino'); bellCount++; },
  ini_open() {}, ini_close() {}, ini_key_exists: (section,key)=>saved.has(key),
  ini_read_string: (section, key, fallback) => saved.get(key) ?? fallback,
  ini_write_string: (section, key, value) => saved.set(key, value),
  base64_encode: value => Buffer.from(value).toString('base64'),
  base64_decode: value => Buffer.from(value, 'base64').toString(),
  string: String, string_copy:(s,i,n)=>s.slice(i-1,i-1+n),string_replace_all:(s,a,b)=>s.replaceAll(a,b),
  string_length:s=>s.length,string_width:s=>s.length*10,string_char_at:(s,i)=>s[i-1],
  string_last_pos:(v,s)=>s.lastIndexOf(v)+1,string_delete:(s,i,n)=>s.slice(0,i-1)+s.slice(i-1+n),
  mouse_check_button_pressed:()=>false,tocar_som_variado(){},
  ini_read_real: (section, key, fallback) => saved.get(key) ?? fallback,
  ini_write_real: (section, key, value) => saved.set(key, value),
  floor: Math.floor, min: Math.min, max: Math.max, abs: Math.abs,
  clamp: (v, a, b) => Math.max(a, Math.min(v, b)),
  point_distance: (x, y, a, b) => Math.hypot(x-a, y-b),
  lerp: (a,b,t) => a + (b-a)*t, exp: Math.exp, sign: Math.sign,
  room_width: 1536, room_height: 1024, view_camera: [0],
  display_set_gui_size() {}, camera_get_view_width: () => 1040, camera_get_view_height: () => 585,
  camera_get_view_x: () => 0, camera_get_view_y: () => 0, camera_set_view_pos() {},
  variable_global_exists: key => Object.hasOwn(ctx.global, key),
  transicao_sala_ativa: () => false, trocar_sala_suave: dest => { destination = dest; },
  keyboard_check_pressed: key => key === pressed, keyboard_check: () => false,
  mouse_check_button: () => false, ord: s => s, array_length: a => a.length, array_push: (a,v) => a.push(v),
  vk_left:'Left', vk_right:'Right', vk_up:'Up', vk_down:'Down', vk_enter:'Enter', vk_escape:'Escape',
  mb_left: 1, delta_time: 16000, mouse_x: 0, mouse_y: 0,
  room:1, rm_cemiterio:4, encontro_sineiro:false, rm_vila: 1, rm_jogo: 2, rm_menu: 3, x: 790, y: 522
});
load(ctx, story, ['capitulo_processar_painel','capitulo_registrar_toque','caderno_definir_modo','historia_carregar','historia_avancar','historia_objetivo','historia_separar_carta','historia_examinar_entrada','caderno_comandos','caderno_salvar_nota','caderno_alternar_modo','caderno_processar_entrada','caderno_quebrar_nota']);
const enterVillage = () => vm.runInContext(read('objects/obj_viajante/Create_0.gml'),ctx);
const step = read('objects/obj_viajante/Step_0.gml').replace(/\bexit;/g,'return;');
function key(s) {
  pressed = s;
  vm.runInContext('(function(){' + step + '})()',ctx);
}
function visit(n) {
  Object.assign(ctx, {x:ctx.pontos_vila[n].x,y:ctx.pontos_vila[n].y});
  key('E');
}
enterVillage();
assert.equal(ctx.painel_historia,'escolha'); key('G');
assert.equal(ctx.global.caderno_guiado,true);
visit(1);
assert.equal(ctx.oferecer_duelo,false);
key('Escape');
visit(0);
assert.equal(saved.get('etapa'),ctx.EtapaVila.Coveiro);
key('Escape');
visit(1);
key('Escape');
assert.equal(destination,undefined);
visit(1);
key('Enter');
assert.equal(destination,ctx.rm_jogo);
assert.equal(ctx.global.modo_partida,'coveiro');
Object.assign(ctx,{
  obj_controlador:{modo_partida:'ia',encontro_coveiro:true},registrar_jogada_recente(){},
});
load(ctx,'scripts/scr_combate/scr_combate.gml',['iniciar_pulo_tropa']);
for (const [dono,entrada] of [['jogador',true],['inimigo',false]]) {
  ctx.iniciar_pulo_tropa({dono},0,0,entrada);
  assert.equal(saved.get('etapa'),ctx.EtapaVila.Coveiro);
}
ctx.iniciar_pulo_tropa({dono:'inimigo', sprite_index:'spr_carta_slime'},0,0,true);
ctx.iniciar_pulo_tropa({dono:'inimigo', sprite_index:'spr_carta_esqueleto'},0,0,true);
assert.equal(saved.get('carta_coveiro'),'spr_carta_slime');
assert.equal(saved.get('etapa'),ctx.EtapaVila.Coveiro);
const flow=read('scripts/scr_fluxo_partida/scr_fluxo_partida.gml');
const end=flow.slice(flow.indexOf('if (partida_encerrada(id))'),flow.indexOf('// Tutorial opcional'));
Object.assign(ctx,{id:1,partida_encerrada:()=>true,encontro_coveiro:true,fim_animacao_timer:55,
  vida_jogador:0,vida_inimigo:10,device_mouse_x_to_gui:()=>0,device_mouse_y_to_gui:()=>0,
  display_get_gui_width:()=>1152,display_get_gui_height:()=>648,point_in_rectangle:()=>false});
pressed='Enter';
vm.runInContext('(function(){'+end+'})()',ctx);
assert.equal(destination,ctx.rm_vila);
assert.equal(saved.get('carta_coveiro'),'spr_carta_slime');
// Se o duelo acabar sem uma convocação, ainda há uma carta para examinar.
ctx.global.historia_carta='';
vm.runInContext('(function(){'+end+'})()',ctx);
assert.equal(saved.get('carta_coveiro'),'spr_carta_esqueleto');
enterVillage();
assert.equal(ctx.global.modo_partida,'ia');
assert.equal(ctx.x,813);
assert.equal(ctx.painel_historia,'carta');
key('Escape'); enterVillage(); visit(1);
assert.equal(ctx.painel_historia,'carta');
key('Enter'); assert.equal(ctx.painel_historia,'traco');
assert.equal(saved.get('etapa'),ctx.EtapaVila.Coveiro);
key('E'); assert.equal(saved.get('etapa'),ctx.EtapaVila.Lembranca);
key('Escape'); visit(0); key('Enter');
assert.ok(ctx.aviso_comparacao);
assert.equal(ctx.painel_historia,'caderno');
key('Right'); key('Right'); key('Enter'); key('Enter');
assert.equal(ctx.painel_historia,'encaixe');
assert.equal(saved.get('etapa'),ctx.EtapaVila.Lembranca);
key('Escape'); key('C'); assert.equal(ctx.comparando_espada,false);
enterVillage(); visit(0); key('Right'); key('Right'); key('Enter');
key('Right'); key('Right'); key('Right'); key('Enter');
assert.equal(saved.get('etapa'),ctx.EtapaVila.EncomendaReconhecida);
delete ctx.global.historia_etapa;
enterVillage();
key('C');
assert.equal(ctx.pagina_caderno,ctx.EtapaVila.EncomendaReconhecida);
key('Left');
key('Left');
assert.equal(ctx.pagina_caderno,1);
key('E');
ctx.keyboard_string='A lâmina tem "marcas" = pistas; será?';
key('C');
assert.equal(ctx.painel_historia,'caderno');
assert.equal(ctx.escrevendo_nota,true);
key('Enter');
const nota=ctx.global.caderno_notas[1];
assert.match(nota,/lâmina/);
key('E'); ctx.keyboard_string='descartar edição'; key('Escape');
assert.equal(ctx.global.caderno_notas[1],nota);
key('Right');
assert.equal(ctx.global.caderno_notas[2],'');
key('G');
key('C');
assert.equal(ctx.painel_historia,'');
enterVillage();
assert.equal(ctx.global.caderno_guiado,false);
assert.equal(ctx.global.caderno_notas[1],nota);
key('C');
key('Right'); assert.equal(ctx.pagina_caderno,3);
key('E'); ctx.keyboard_string='w'.repeat(240); key('Enter');
assert.equal(ctx.global.caderno_notas[3].length,220);
assert.ok(ctx.caderno_quebrar_nota('w'.repeat(220),380).split('\n').every(line=>line.length<=38));
key('E'); ctx.keyboard_string=''; key('Enter'); enterVillage();
assert.equal(ctx.global.caderno_notas[3],'');
visit(2); key('Escape');
assert.equal(saved.get('etapa'),ctx.EtapaVila.EncomendaReconhecida);
visit(1); assert.equal(bellCount,1); assert.equal(saved.get('etapa'),ctx.EtapaVila.PlacaEntregue);
enterVillage(); visit(1); key('Escape'); assert.equal(bellCount,1);
visit(2); assert.equal(saved.get('etapa'),ctx.EtapaVila.TorreVisitada);
enterVillage(); key('C'); assert.equal(ctx.pagina_caderno,5);
assert.equal(ctx.global.caderno_notas[1],nota);
// Um save que já chegou à torre segue direto ao capítulo, inclusive sem preferência antiga.
saved.delete('guiado'); enterVillage(); assert.equal(ctx.painel_historia,'');
ctx.snd_metal_golpe='metal';
const pulses=[];
ctx.audio_play_sound=(sound,priority,loop,vol,offset,pitch)=>pulses.push({sound,pitch});
visit(0); assert.equal(ctx.painel_historia,'bigorna');
for(let tick=0;tick<155;tick++) key('');
assert.equal(ctx.global.historia_etapa,ctx.EtapaVila.RitmoAprendido);
assert.equal(pulses.length,3); assert.ok(pulses[2].pitch<pulses[1].pitch);
key('Escape'); visit(1); assert.equal(destination,ctx.rm_cemiterio);
ctx.room=ctx.rm_cemiterio; enterVillage(); visit(0);
let ringing=false;
ctx.keyboard_check=k=>ringing && k==='E';
function ring(ticks) {
  ringing=true; key('E'); for(let i=1;i<ticks;i++) key('');
  ringing=false; key('');
}
ring(3);ring(4);ring(5);assert.equal(ctx.toques_sinos.length,0);
assert.equal(ctx.global.historia_etapa,ctx.EtapaVila.RitmoAprendido);
ring(4);ring(4);ring(35);
assert.equal(ctx.global.historia_etapa,ctx.EtapaVila.NomeRestaurado);
key('Escape');visit(1); assert.equal(destination,ctx.rm_vila);
ctx.room=ctx.rm_vila; enterVillage(); visit(2); key('Enter');
assert.equal(destination,ctx.rm_jogo); assert.equal(ctx.global.modo_partida,'sineiro');
ctx.encontro_sineiro=true; ctx.encontro_coveiro=false; pressed='Enter';
vm.runInContext('(function(){'+end+'})()',ctx);
assert.equal(ctx.global.historia_etapa,ctx.EtapaVila.NomeRestaurado);
enterVillage();assert.equal(ctx.x,1280); visit(2);key('Enter');
ctx.vida_jogador=9;ctx.vida_inimigo=0;pressed='Enter';
vm.runInContext('(function(){'+end+'})()',ctx);
assert.equal(ctx.global.historia_etapa,ctx.EtapaVila.SineiroVencido);
enterVillage();visit(0); assert.equal(ctx.painel_historia,'entrega');
assert.equal(saved.get('etapa'),ctx.EtapaVila.EspadaEntregue);
enterVillage();assert.equal(ctx.global.caderno_notas[1],nota);
ctx.encontro_sineiro=false;ctx.encontro_coveiro=true;

console.log('OK: oficina, encontro, descoberta, retorno e caderno salvo');

// A carta marcada também pode ser virada na prévia durante o duelo.
const preview = flow.slice(flow.indexOf('if (carta_preview != noone)'),
  flow.indexOf('var _botoes_direita_x1', flow.indexOf('if (carta_preview != noone)')));
const marked = {lane_atual:1};
Object.assign(ctx,{noone:null, carta_do_coveiro:marked, carta_preview:marked,
  mostrando_traco:false, instance_exists:Boolean, turno:'jogador', mb_right:2});
ctx.global.historia_etapa = ctx.EtapaVila.Coveiro;
function previewKey(key) {
  pressed = key;
  vm.runInContext('(function(){'+preview+'})()',ctx);
}
previewKey('E');
assert.equal(ctx.mostrando_traco,true);
previewKey('Escape');
assert.equal(ctx.mostrando_traco,false);
ctx.carta_preview = {lane_atual:2};
previewKey('E');
assert.equal(ctx.mostrando_traco,false);
ctx.carta_preview = marked;
previewKey('E'); previewKey('E');
assert.equal(ctx.global.historia_etapa,ctx.EtapaVila.Lembranca);
assert.equal(ctx.mostrando_traco,false);

// A passada acompanha a distância real: teclado, clique e colisão usam o mesmo ciclo.
let held = '', following = false, drawn;
const walkingFrames = {};
for (const view of ['frente','costas']) {
  const name = 'spr_viajante_' + view;
  const folder = 'sprites/' + name + '/';
  const sprite = JSON.parse(read(folder + name + '.yy').replace(/,(?=\s*[}\]])/g,''));
  const keys = sprite.sequence.tracks[0].keyframes.Keyframes;
  assert.equal(keys.length,sprite.frames.length);
  assert.equal(sprite.sequence.length,keys.length);
  assert.ok(keys.length > 1);
  for (const [index,key] of keys.entries()) {
    const frame = sprite.frames[index].name;
    assert.equal(key.Key,index);
    assert.equal(key.Channels['0'].Id.name,frame);
    const root = path.resolve(__dirname,'../..',folder);
    assert.deepEqual(fs.readFileSync(path.join(root,frame+'.png')),
      fs.readFileSync(path.join(root,'layers',frame,sprite.layers[0].name+'.png')));
  }
  walkingFrames[view] = keys.length;
}
Object.assign(ctx, {
  frac: value => value - Math.trunc(value),
  keyboard_check: code => held !== '' && code === held,
  mouse_check_button: () => following,
  spr_viajante_frente: 'frente', spr_viajante_costas: 'costas', c_white: 0xffffff,
  sprite_get_number: view => walkingFrames[view],
  draw_get_alpha: () => 1, draw_get_color: () => 0xffffff,
  draw_set_color() {}, draw_set_alpha() {}, draw_ellipse() {}, make_color_rgb() {},
  draw_sprite_ext: (view, frame) => { drawn = {view, frame}; }
});
const draw = read('objects/obj_viajante/Draw_0.gml');
const sample = () => { drawn=undefined; vm.runInContext(draw, ctx); return drawn; };
enterVillage();
ctx.x = 790; ctx.y = 525; ctx.mouse_x = 1450; ctx.mouse_y = 650;
held = 'D';
const seen=new Set();
for (let tick=0; tick<45; tick++) {
  key(''); sample(); assert.equal(drawn.view,'frente');
  assert.ok(Number.isInteger(drawn.frame) && drawn.frame>0 && drawn.frame<walkingFrames.frente);
  seen.add(drawn.frame);
}
assert.equal(seen.size,walkingFrames.frente-1);
held = ''; key(''); assert.equal(sample().frame, 0);
following = true; ctx.mouse_y = 245; key('');
assert.equal(sample().view, 'costas'); assert.ok(drawn.frame > 0 && drawn.frame < walkingFrames.costas);
following = false; ctx.x = ctx.room_width - 26; held = 'D';
const phaseAtWall = ctx.passada;
key(''); assert.equal(ctx.passada, phaseAtWall); assert.equal(sample().frame, 0);
key('C'); assert.equal(sample().frame, 0);

// A terceira badalada recolhe as duas tropas da fileira marcada sem simular morte nem compra do monte.
load(ctx,story,['sineiro_tocar_no_tabuleiro']);
const hand=[], discarded=[], removed=[];
const ally={dono:'jogador',categoria:'tropa',funcao_dados_origem:()=>1,itens_equipados:['item'],x:1,y:2};
const enemy={...ally,dono:'inimigo',funcao_dados_origem:()=>2,itens_equipados:[]};
const other={...ally};
const slots=Array.from({length:3},()=>Array.from({length:5},()=>({ocupado:false,carta_atual:null})));
for(const [lane,pos,card] of [[1,0,enemy],[1,4,ally],[2,2,other]]) Object.assign(slots[lane][pos],{ocupado:true,carta_atual:card});
Object.assign(ctx,{buscar_slot:(lane,pos)=>slots[lane][pos],comprar_carta_do_deck_por_funcao:f=>hand.push(f),
  descartar_itens_da_tropa:(items,owner)=>discarded.push(...items),instance_destroy:c=>removed.push(c)});
const boss={fileira_sino:1,badaladas_sineiro:0,mao_inimigo:[],carta_preview:ally,tropa_selecionada:ally,carta_menu_aberto:ally};
ctx.sineiro_tocar_no_tabuleiro(boss);ctx.sineiro_tocar_no_tabuleiro(boss);
assert.equal(removed.length,0);
ctx.sineiro_tocar_no_tabuleiro(boss);
assert.deepEqual(removed,[enemy,ally]);assert.deepEqual(discarded,['item']);
assert.equal(hand[0],ally.funcao_dados_origem); assert.equal(boss.mao_inimigo[0],enemy.funcao_dados_origem);
assert.equal(slots[1][4].ocupado,false);assert.equal(slots[1][0].carta_atual,null);
assert.equal(slots[2][2].carta_atual,other); assert.equal(boss.carta_preview,null);
assert.equal(boss.fileira_sino,2);assert.equal(boss.badaladas_sineiro,0);
