var _largura = display_get_gui_width();
var _altura = display_get_gui_height();
var _tinta = make_color_rgb(45, 37, 30);
var _papel = make_color_rgb(244, 232, 210);
draw_set_font(Fontenil);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
if (painel_historia == "escolha" || painel_historia == "bigorna" || painel_historia == "sinos" || painel_historia == "entrega") {
    capitulo_desenhar_painel();
} else if (painel_historia == "caderno") {
    caderno_desenhar();
} else if (painel_historia == "carta" || painel_historia == "traco" || painel_historia == "encaixe") {
    historia_desenhar_exame();
} else if (painel_historia != "") {
    draw_set_alpha(0.50);
    draw_set_color(c_black);
    draw_rectangle(0, 0, _largura, _altura, false);
    draw_set_alpha(1);
    var _x = _largura / 2 - 300;
    var _y = _altura / 2 - 156;
    draw_set_color(_papel);
    draw_roundrect(_x, _y, _x + 600, _y + 312, false);
    draw_set_color(_tinta);
    draw_text(_x + 28, _y + 22, titulo_historia);
    draw_text_ext_transformed(_x + 28, _y + 73, texto_historia, -1, 544 / 0.78, 0.78, 0.78, 0);
    var _acao = oferecer_duelo ? (ponto_proximo == 2 ? "E / Enter   Desafiar o Sineiro      Esc   Voltar" : "E / Enter   Jogar com o coveiro      Esc   Voltar") : "E / Esc   Fechar";
    draw_text_transformed(_x + 28, _y + 271, _acao, 0.68, 0.68, 0);
} else {
    var _alvo = (no_cemiterio && global.historia_etapa == EtapaVila.RitmoAprendido)
        ? "Examine os sinos junto à lápide." : historia_objetivo();
    var _dica = "WASD / Setas   Andar      Segure o clique   Seguir      C   Caderno      Esc   " + (no_cemiterio ? "Praça" : "Menu");
    draw_set_color(_tinta);
    if (global.caderno_guiado) draw_roundrect(16, 14, 44 + string_width(_alvo) * 0.74, 53, false);
    draw_roundrect(16, _altura - 42, 44 + string_width(_dica) * 0.59, _altura - 12, false);
    draw_set_color(_papel);
    if (global.caderno_guiado) draw_text_transformed(30, 21, _alvo, 0.74, 0.74, 0);
    draw_text_transformed(30, _altura - 37, _dica, 0.59, 0.59, 0);
    if (ponto_proximo >= 0) {
        var _nome = "[E]  " + pontos_vila[ponto_proximo].nome;
        var _meio = _largura / 2;
        var _metade = string_width(_nome) * 0.39 + 15;
        draw_set_color(_tinta);
        draw_roundrect(_meio - _metade, _altura - 100, _meio + _metade, _altura - 60, false);
        draw_set_color(_papel);
        draw_set_halign(fa_center);
        draw_text_transformed(_meio, _altura - 94, _nome, 0.78, 0.78, 0);
    }
}
draw_set_halign(fa_left);
draw_set_color(c_white);
draw_set_alpha(1);
draw_set_font(-1);
