var _a = draw_get_alpha(), _cor = draw_get_color();
draw_set_color(make_color_rgb(69,55,41));
draw_set_alpha(0.19);
draw_ellipse(x-30*escala_viajante,y-8*escala_viajante,x+30*escala_viajante,y+6*escala_viajante,false);
draw_set_alpha(1);
if (no_cemiterio && global.historia_etapa >= EtapaVila.NomeRestaurado) {
    draw_set_alpha(1);
    draw_set_font(Fontenil);
    draw_set_halign(fa_center);
    draw_set_color(make_color_rgb(208,195,165));
    draw_text_transformed(768,252,"Lia",0.95,0.95,0);
    draw_set_halign(fa_left);
    draw_set_font(-1);
}
var _sprite = de_costas ? spr_viajante_costas : spr_viajante_frente;
draw_set_color(c_white);
// Quadro zero em repouso; os demais mostram um ciclo completo de passos.
var _quadro = 0;
if (andando && painel_historia == "") {
    var _passos = sprite_get_number(_sprite) - 1;
    if (_passos > 0) _quadro = 1 + floor(passada * _passos);
}
draw_sprite_ext(_sprite, _quadro, x, y, lado * escala_viajante, escala_viajante, 0, c_white, 1);
draw_set_color(_cor);
draw_set_alpha(_a);
