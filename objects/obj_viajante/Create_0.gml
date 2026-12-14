display_set_gui_size(1152, 648);
historia_carregar();
pagina_caderno = global.historia_etapa;
ultima_etapa_lida = global.historia_etapa;
escrevendo_nota = false;
no_cemiterio = room == rm_cemiterio;
var _voltando_da_mesa = variable_global_exists("modo_partida") && (global.modo_partida == "coveiro" || global.modo_partida == "sineiro");
if (_voltando_da_mesa) {
    x = global.modo_partida == "sineiro" ? 1280 : 813;
    y = global.modo_partida == "sineiro" ? 505 : 293;
    global.modo_partida = "ia";
}
if (variable_global_exists("saindo_cemiterio") && global.saindo_cemiterio) {
    global.saindo_cemiterio = false;
    x = 813;
    y = 315;
}
pontos_vila = no_cemiterio ? [
    {nome:"Os três sinos", x:768, y:375}, {nome:"Voltar à praça", x:768, y:935}
] : [
    {nome:"Ferraria", x:403, y:496},
    {nome:"Portão do cemitério", x:813, y:273},
    {nome:"Torre do sino", x:1280, y:480}
];
ponto_proximo = -1;
painel_historia = (_voltando_da_mesa && global.historia_etapa == EtapaVila.Coveiro
    && global.historia_carta != "") ? "carta" : "";
if (global.escolher_caderno) painel_historia = "escolha";
tempo_ritmo = 0;
golpes_bigorna = 0;
toques_sinos = [];
segurando_sino = false;
aviso_sinos = "";
comparando_espada = false;
desvio_decalque = 0;
aviso_comparacao = "";
titulo_historia = "";
texto_historia = "";
oferecer_duelo = false;

camara = view_camera[0];
largura_vista = camera_get_view_width(camara);
altura_vista = camera_get_view_height(camara);
camera_set_view_pos(camara, clamp(x - largura_vista / 2, 0, room_width - largura_vista),
    clamp(y - altura_vista * 0.62, 0, room_height - altura_vista));

lado = 1;
de_costas = false;
passada = 0;
andando = false;
escala_viajante = 0.51;
mouse_liberado = false;

// Limite norte da praça em coordenadas dos pés, seguindo oficina, portão e torre.
borda_praca = [[0,485],[155,486],[174,512],[300,519],[333,476],[506,437],
    [539,249],[720,249],[814,255],[926,241],[1085,224],[1121,431],
    [1264,450],[1375,466],[1448,414],[1536,411]];
limite_norte = function(_px) {
    if (no_cemiterio) return 360 + max(0, abs(_px-768)-440)*0.48;
    for (var i = 1; i < array_length(borda_praca); i++) {
        var _b = borda_praca[i];
        if (_px <= _b[0]) {
            var _a = borda_praca[i-1];
            return lerp(_a[1], _b[1], (_px - _a[0]) / (_b[0] - _a[0]));
        }
    }
    return borda_praca[array_length(borda_praca)-1][1];
};
