enum EtapaVila {
    Oficina,
    Coveiro,
    Lembranca,
    EncomendaReconhecida,
    PlacaEntregue,
    TorreVisitada,
    RitmoAprendido,
    NomeRestaurado,
    SineiroVencido,
    EspadaEntregue
}

function historia_carregar() {
    ini_open("kartha_historia.ini");
    global.historia_etapa = clamp(floor(ini_read_real("vila", "etapa", EtapaVila.Oficina)),
        EtapaVila.Oficina, EtapaVila.EspadaEntregue);
    global.historia_carta = ini_read_string("vila", "carta_coveiro", "");
    global.escolher_caderno = !ini_key_exists("caderno", "guiado") && !ini_key_exists("vila", "etapa");
    global.caderno_guiado = ini_read_real("caderno", "guiado", 1) != 0;
    global.caderno_notas = [];
    for (var _i = 0; _i <= EtapaVila.EspadaEntregue; _i++) {
        var _salva = ini_read_string("caderno", "nota_" + string(_i), "");
        global.caderno_notas[_i] = (_salva == "") ? "" : base64_decode(_salva);
    }
    ini_close();
}

function historia_avancar(_esperada, _nova) {
    if (global.historia_etapa != _esperada) return false;
    ini_open("kartha_historia.ini");
    ini_write_real("vila", "etapa", _nova);
    ini_close();
    global.historia_etapa = _nova;
    return true;
}

// O nome do recurso continua válido se o GameMaker reordenar os sprites.
function historia_separar_carta(_sprite) {
    if (global.historia_etapa != EtapaVila.Coveiro || global.historia_carta != "") return false;
    global.historia_carta = sprite_get_name(_sprite);
    ini_open("kartha_historia.ini");
    ini_write_string("vila", "carta_coveiro", global.historia_carta);
    ini_close();
    return true;
}

function historia_objetivo() {
    switch (global.historia_etapa) {
        case EtapaVila.Oficina: return "Examine a encomenda na ferraria.";
        case EtapaVila.Coveiro: return global.historia_carta == "" ? "Leve a espada ao portão do cemitério." : "Examine a carta que o coveiro separou.";
        case EtapaVila.Lembranca: return "Volte à ferraria com a lembrança do coveiro.";
        case EtapaVila.EncomendaReconhecida: return "Leve a plaquinha à lápide raspada.";
        case EtapaVila.PlacaEntregue: return "Investigue a badalada na torre.";
        case EtapaVila.TorreVisitada: return "Investigue as marcas da bigorna na ferraria.";
        case EtapaVila.RitmoAprendido: return "Atravesse o portão e examine os três sinos.";
        case EtapaVila.NomeRestaurado: return "Encontre o Sineiro na torre.";
        case EtapaVila.SineiroVencido: return "Volte à ferraria para a entrega da espada.";
    }
    return "A espada foi entregue. Capítulo da vila concluído.";
}

// Cada descoberta abre uma folha. O recorte é da própria praça da vila.
function caderno_folhas() {
    static _folhas = [
        { local: "Cemitério", titulo: "A lápide raspada",
          pista: "Uma badalada apagou um nome. A pedra continua de pé, mas ninguém na vila se lembra de quem foi enterrado ali.",
          recorte: [565, 0, 496, 194] },
        { local: "Ferraria", titulo: "Uma espada por entregar",
          pista: "O ferreiro abriu espaço na empunhadura para um dedo mínimo dobrado. Ainda se lembra de fazer o encaixe.",
          recorte: [52, 264, 496, 194] },
        { local: "Portão do cemitério", titulo: "A mão que desenhava",
          pista: "Ao virar uma carta, o coveiro lembrou da artesã. Ela segurava o lápis com o dedo mínimo recolhido.",
          recorte: [554, 94, 496, 194] },
        { local: "Ferraria", titulo: "O verso da plaquinha",
          pista: "O desenho do coveiro cabe na empunhadura. No verso da plaquinha, o ferreiro reconheceu a dedicatória que escreveu para a irmã.",
          recorte: [190, 186, 496, 194] },
        { local: "Cemitério", titulo: "A pedra e o bronze",
          pista: "Quando a plaquinha tocou a pedra, o sino bateu uma vez. O som veio do alto da torre.",
          recorte: [565, 0, 496, 194] },
        { local: "Torre do sino", titulo: "A corda cortada",
          pista: "A ponta da corda estava coberta de pó. Como o sino tocou?",
          recorte: [1060, 120, 460, 194] },
        { local: "Ferraria", titulo: "O ritmo da bigorna", pista: "Dois golpes curtos. O terceiro ressoa até o ferreiro mergulhar o metal na água.", recorte: [60, 231, 496, 194] },
        { local: "Cemitério", titulo: "Um nome na pedra", pista: "A pedra voltou a guardar o nome de Lia, irmã do ferreiro.", recorte: [519, 145, 496, 194] },
        { local: "Torre do sino", titulo: "A última badalada", pista: "As tropas do Sineiro também ouviram o sino. A passagem ficou livre.", recorte: [1030, 80, 496, 194] },
        { local: "Ferraria", titulo: "A espada entregue", pista: "Lia voltou à oficina. O dedo dobrado coube na empunhadura. O coveiro registrou a entrega à luz do dia.", recorte: [60, 231, 496, 194] }
    ];
    return _folhas;
}

function caderno_salvar_nota(_pagina, _texto) {
    if (global.caderno_notas[_pagina] == _texto) return;
    ini_open("kartha_historia.ini");
    ini_write_string("caderno", "nota_" + string(_pagina), base64_encode(_texto));
    ini_close();
    global.caderno_notas[_pagina] = _texto;
}

function caderno_alternar_modo() {
    caderno_definir_modo(!global.caderno_guiado);
}

function caderno_definir_modo(_guiado) {
    global.escolher_caderno = false;
    global.caderno_guiado = _guiado;
    ini_open("kartha_historia.ini");
    ini_write_real("caderno", "guiado", global.caderno_guiado);
    ini_close();
}

// Coordenadas da GUI fixa da vila, relativas ao centro do livro.
// A mesma faixa desenha e recebe os cliques dos comandos.
function caderno_comandos(_edita, _pagina) {
    if (_edita) return [
        {x:-194, largura:180, acao:"cancelar", texto:"Esc  Cancelar", ativo:true},
        {x:14, largura:180, acao:"salvar", texto:"Enter  Salvar", ativo:true}
    ];
    return [
        {x:-477, largura:126, acao:"anterior", texto:"<  Anterior", ativo:_pagina > 0},
        {x:-337, largura:126, acao:"proxima", texto:"Próxima  >", ativo:_pagina < global.historia_etapa},
        {x:-164, largura:185, acao:"modo", texto:global.caderno_guiado ? "G  Modo guiado" : "G  Modo livre", ativo:true},
        {x:45, largura:190, acao:"escrever", texto:"E  Escrever", ativo:true},
        {x:335, largura:142, acao:"fechar", texto:"Esc  Fechar", ativo:true}
    ];
}

function caderno_processar_entrada() {
    var _acao = "";
    if (escrevendo_nota) {
        keyboard_string = string_copy(string_replace_all(string_replace_all(keyboard_string, "\r", ""), "\n", " "), 1, 220);
        if (keyboard_check_pressed(vk_escape)) _acao = "cancelar";
        if (keyboard_check_pressed(vk_enter)) _acao = "salvar";
    } else {
        if (keyboard_check_pressed(vk_escape) || keyboard_check_pressed(ord("C"))) _acao = "fechar";
        if (keyboard_check_pressed(vk_left)) _acao = "anterior";
        if (keyboard_check_pressed(vk_right)) _acao = "proxima";
        if (keyboard_check_pressed(ord("E"))) _acao = "escrever";
        if (keyboard_check_pressed(ord("G"))) _acao = "modo";
        if (comparando_espada && keyboard_check_pressed(vk_enter)) _acao = "sobrepor";
    }
    if (mouse_check_button_pressed(mb_left)) {
        var _mx = device_mouse_x_to_gui(0) - display_get_gui_width()/2;
        var _my = device_mouse_y_to_gui(0) - display_get_gui_height()/2;
        var _botoes = caderno_comandos(escrevendo_nota, pagina_caderno);
        for (var _i = 0; _i < array_length(_botoes); _i++) {
            var _b = _botoes[_i];
            if (point_in_rectangle(_mx, _my, _b.x, 249, _b.x + _b.largura, 291))
                _acao = _b.acao;
        }
        if (comparando_espada && !escrevendo_nota && point_in_rectangle(_mx, _my, -448, 113, -61, 164))
            _acao = "sobrepor";
        if (!escrevendo_nota && point_in_rectangle(_mx, _my, 46, -112, 436, 160)) _acao = "escrever";
    }
    switch (_acao) {
        case "anterior":
        case "proxima":
            var _nova = clamp(pagina_caderno + (_acao == "anterior" ? -1 : 1), 0, global.historia_etapa);
            if (_nova != pagina_caderno) tocar_som_variado("pagina", 0.22);
            pagina_caderno = _nova;
            aviso_comparacao = "";
            break;
        case "sobrepor":
            if (pagina_caderno == EtapaVila.Lembranca) {
                desvio_decalque = -60;
                aviso_comparacao = "";
                painel_historia = "encaixe";
            } else aviso_comparacao = "Este recorte não acompanha a empunhadura.";
            break;
        case "escrever":
            keyboard_string = global.caderno_notas[pagina_caderno];
            escrevendo_nota = true;
            break;
        case "salvar":
            caderno_salvar_nota(pagina_caderno, keyboard_string);
            keyboard_string = "";
            escrevendo_nota = false;
            break;
        case "cancelar":
            keyboard_string = "";
            escrevendo_nota = false;
            break;
        case "modo":
            caderno_alternar_modo();
            break;
        case "fechar":
            comparando_espada = false;
            painel_historia = "";
            mouse_liberado = false;
            tocar_som_variado("painel_fechar", 0.22);
            break;
    }
}

// Quebra também palavras longas, mantendo a escrita dentro da folha.
function caderno_quebrar_nota(_texto, _largura) {
    var _linhas = "";
    var _linha = "";
    for (var _i = 1; _i <= string_length(_texto); _i++) {
        var _letra = string_char_at(_texto, _i);
        if (string_width(_linha + _letra) > _largura) {
            var _corte = string_last_pos(" ", _linha);
            if (_corte > 0) {
                _linhas += string_copy(_linha, 1, _corte - 1) + "\n";
                _linha = string_delete(_linha, 1, _corte);
            } else {
                _linhas += _linha + "\n";
                _linha = "";
            }
        }
        _linha += _letra;
    }
    return _linhas + _linha;
}

function caderno_desenhar() {
    var _cx = display_get_gui_width()/2, _cy = display_get_gui_height()/2;
    var _tinta = make_color_rgb(47, 37, 34), _secundaria = make_color_rgb(82, 61, 48);
    var _folhas = caderno_folhas();
    var _folha = _folhas[pagina_caderno];
    draw_set_color(c_black);
    draw_set_alpha(0.64);
    draw_rectangle(0, 0, _cx*2, _cy*2, false);
    draw_set_alpha(1);
    draw_set_color(c_white);
    draw_sprite_stretched(spr_livro_moldura, 0, _cx-506, _cy-240, 1012, 480);
    draw_sprite_stretched(spr_livro_pagina, 0, _cx-486, _cy-222, 479, 444);
    draw_sprite_stretched(spr_livro_pagina, 0, _cx+7, _cy-222, 479, 444);
    var _x = _cx-445, _rx = _cx+48;
    draw_set_color(_secundaria);
    desenhar_texto_interface(_x, _cy-192, "Caderno da vila   /   " + _folha.local, 0.68);
    draw_set_color(_tinta);
    desenhar_texto_ajustado_ui(global.caderno_guiado ? _folha.titulo : _folha.local, _x, _cy-154, 390, 1.08);
    var _r = _folha.recorte;
    if (pagina_caderno == EtapaVila.Lembranca) historia_desenhar_mao(_x+190, _cy-25, 1.25);
    else draw_sprite_part_ext(pagina_caderno == EtapaVila.NomeRestaurado ? spr_cemiterio_sinos : spr_vila_praca, 0, _r[0], _r[1], _r[2], _r[3], _x, _cy-104, 0.78, 0.78, c_white, 1);
    if (comparando_espada && !escrevendo_nota) {
        var _orientacao = aviso_comparacao;
        if (_orientacao == "") _orientacao = global.caderno_guiado ? "Que marca caberia no entalhe do dedo mínimo?" : "A espada está sobre a bancada.";
        desenhar_texto_interface_ext(_x, _cy+55, _orientacao, -1, 388, 0.72);
        draw_roundrect(_cx-448, _cy+113, _cx-61, _cy+164, true);
        desenhar_texto_interface(_x+14, _cy+125, "Enter   Sobrepor esta folha", 0.78);
    } else if (global.caderno_guiado)
        desenhar_texto_interface_ext(_x, _cy+62, _folha.pista, -1, 388, 0.82);
    draw_set_color(_secundaria);
    desenhar_texto_interface(_x, _cy+177, "Folha " + string(pagina_caderno+1) + " de " + string(global.historia_etapa+1), 0.65);

    draw_set_color(_tinta);
    desenhar_texto_interface(_rx, _cy-156, "Minhas anotações", 1.06);
    var _nota = escrevendo_nota ? keyboard_string : global.caderno_notas[pagina_caderno];
    var _texto = _nota;
    if (escrevendo_nota && (current_time div 500) mod 2 == 0) _texto += "|";
    if (!escrevendo_nota && _nota == "") {
        draw_set_color(_secundaria);
        _texto = "Clique aqui para escrever o que descobriu.";
    }
    desenhar_texto_interface(_rx, _cy-96, caderno_quebrar_nota(_texto, 385 / 0.82), 0.82);
    if (escrevendo_nota) {
        draw_set_color(_secundaria);
        desenhar_texto_interface(_rx, _cy+177, string(string_length(_nota)) + " / 220", 0.65);
    }
    var _botoes = caderno_comandos(escrevendo_nota, pagina_caderno);
    var _mx = device_mouse_x_to_gui(0), _my = device_mouse_y_to_gui(0);
    for (var _i = 0; _i < array_length(_botoes); _i++) {
        var _b = _botoes[_i];
        var _bx = _cx+_b.x;
        var _sobre = point_in_rectangle(_mx, _my, _bx, _cy+249, _bx+_b.largura, _cy+291);
        var _ativo = _b.ativo;
        draw_set_alpha(_ativo ? 1 : 0.48);
        draw_set_color(_ativo && _sobre ? make_color_rgb(95, 71, 54) : _tinta);
        draw_roundrect(_bx, _cy+249, _bx+_b.largura, _cy+291, false);
        draw_set_halign(fa_center);
        draw_set_color(make_color_rgb(244, 232, 210));
        desenhar_texto_interface(_bx+_b.largura/2, _cy+257, _b.texto, 0.77);
    }
    draw_set_alpha(1);
    draw_set_halign(fa_left);
}

function historia_examinar_entrada() {
    var _encaixe = painel_historia == "encaixe";
    var _clique = mouse_check_button_pressed(mb_left);
    var _mx = device_mouse_x_to_gui(0) - display_get_gui_width()/2;
    var _my = device_mouse_y_to_gui(0) - display_get_gui_height()/2;
    if (keyboard_check_pressed(vk_escape) || (_clique && point_in_rectangle(_mx, _my, 195, -195, 325, -153))) {
        painel_historia = _encaixe ? "caderno" : "";
        aviso_comparacao = "";
        mouse_liberado = false;
        return;
    }
    if (_encaixe) {
        var _direita = keyboard_check_pressed(vk_right) || (_clique && point_in_rectangle(_mx,_my,102,131,163,185));
        var _esquerda = keyboard_check_pressed(vk_left) || (_clique && point_in_rectangle(_mx,_my,-163,131,-102,185));
        if (_direita || _esquerda) {
            desvio_decalque = clamp(desvio_decalque + (_direita - _esquerda)*20, -120, 120);
            aviso_comparacao = "";
        }
    }
    var _confirmar = keyboard_check_pressed(vk_enter) || keyboard_check_pressed(ord("E"))
        || (_clique && point_in_rectangle(_mx, _my, -96, 131, 96, 185));
    if (!_confirmar) return;
    switch (painel_historia) {
        case "carta":
            painel_historia = "traco";
            tocar_som_variado("pagina", 0.26);
            break;
        case "traco":
            historia_avancar(EtapaVila.Coveiro, EtapaVila.Lembranca);
            titulo_historia = "A mão que desenhava";
            texto_historia = "Você copia o traço no caderno. Três dedos deixam sulcos compridos no papel. O último se dobra para dentro.";
            painel_historia = "local";
            break;
        case "encaixe":
            if (desvio_decalque != 0) {
                aviso_comparacao = "O traço ainda passa por cima da madeira.";
                return;
            }
            historia_avancar(EtapaVila.Lembranca, EtapaVila.EncomendaReconhecida);
            comparando_espada = false;
            tocar_som_variado("encaixe", 0.28);
            titulo_historia = "Para minha irmã";
            texto_historia = "O dedo dobrado assenta no entalhe curto. Ao ver como a mão segurava a espada, o ferreiro vira a plaquinha da encomenda. Para minha irmã. Ele solta o cordão e entrega a plaquinha a você.";
            painel_historia = "local";
            break;
    }
    mouse_liberado = false;
}

// Contorno do decalque. As pontas dos dedos correspondem aos entalhes do cabo.
function historia_desenhar_mao(_x, _y, _s) {
    static _contorno = [[-66,-55],[-47,-64],[-23,-67],[33,-66],[58,-53],[69,-33],[68,3],
        [55,19],[42,20],[34,13],[34,6],[44,-2],[39,-14],[30,-15],[30,17],
        [26,30],[19,33],[10,28],[8,16],[8,-15],[6,22],[1,37],[-7,40],
        [-17,36],[-20,25],[-20,-17],[-22,17],[-27,30],[-36,33],[-44,28],
        [-47,15],[-46,-15],[-56,-2],[-67,4],[-78,0],[-82,-8],[-79,-16],
        [-65,-32],[-57,-43],[-66,-55]];
    for (var _i = 1; _i < array_length(_contorno); _i++) {
        var _a = _contorno[_i-1], _b = _contorno[_i];
        draw_line_width(_x+_a[0]*_s,_y+_a[1]*_s,_x+_b[0]*_s,_y+_b[1]*_s,2.3*_s);
    }
    for (var _j = 0; _j < 3; _j++) {
        var _marca = _x+(-40+_j*28)*_s;
        draw_line(_marca,_y-5*_s,_marca+8*_s,_y-7*_s);
    }
}

function historia_desenhar_empunhadura(_x, _y) {
    static _cabo = [[-87,-20],[78,-20],[78,20],[55,19],[42,20],[34,13],[34,6],
        [44,-2],[39,-14],[30,-15],[30,17],[26,30],[19,33],[10,28],[8,16],
        [6,22],[1,37],[-7,40],[-17,36],[-20,25],[-22,17],[-27,30],[-36,33],
        [-44,28],[-47,15],[-77,15],[-87,19],[-87,-20]];
    draw_set_color(make_color_rgb(83,62,47));
    for (var _i = 1; _i < array_length(_cabo); _i++) {
        var _a = _cabo[_i-1], _b = _cabo[_i];
        draw_line_width(_x+_a[0],_y+_a[1],_x+_b[0],_y+_b[1],3);
    }
    draw_roundrect(_x-101,_y-27,_x-86,_y+25,true);
    draw_roundrect(_x+78,_y-50,_x+88,_y+51,true);
    draw_triangle(_x+89,_y-18,_x+205,_y,_x+89,_y+18,true);
    draw_line(_x+91,_y,_x+186,_y);
}

function historia_desenhar_exame() {
    var _cx = display_get_gui_width()/2, _cy = display_get_gui_height()/2;
    var _encaixe = painel_historia == "encaixe";
    var _frente = painel_historia == "carta";
    var _tinta = make_color_rgb(49,39,35);
    draw_set_color(c_black);
    draw_set_alpha(0.66);
    draw_rectangle(0,0,_cx*2,_cy*2,false);
    draw_set_alpha(1);
    draw_set_color(c_white);
    draw_sprite_stretched(spr_livro_pagina,0,_cx-354,_cy-213,708,426);
    draw_set_color(_tinta);
    desenhar_texto_interface(_cx-310,_cy-180,_encaixe ? "Na bancada do ferreiro" : "A carta do coveiro",1.02);
    draw_set_halign(fa_center);
    desenhar_texto_interface(_cx+260,_cy-182,"Esc   Voltar",0.72);
    if (_encaixe) {
        historia_desenhar_empunhadura(_cx-40,_cy-15);
        draw_set_color(make_color_rgb(57,85,93));
        historia_desenhar_mao(_cx-40+desvio_decalque,_cy-15,1);
    } else if (_frente) {
        var _sprite = asset_get_index(global.historia_carta);
        if (!sprite_exists(_sprite)) _sprite = spr_carta_esqueleto;
        draw_set_color(c_white);
        draw_sprite_stretched(_sprite,0,_cx-66,_cy-122,132,171);
    } else {
        draw_roundrect(_cx-87,_cy-119,_cx+87,_cy+62,true);
        historia_desenhar_mao(_cx,_cy-14,0.92);
    }
    draw_set_color(_tinta);
    var _dica = _frente ? "A carta tem marcas fundas no verso." : "Sob a luz, aparece a marca da mão que segurava o papel.";
    if (_encaixe) _dica = aviso_comparacao != "" ? aviso_comparacao : "Use as setas para deslizar o decalque sobre o cabo.";
    desenhar_texto_ajustado_ui(_dica,_cx,_cy+80,615,0.79);
    if (_encaixe) {
        draw_roundrect(_cx-163,_cy+131,_cx-102,_cy+185,true);
        draw_roundrect(_cx+102,_cy+131,_cx+163,_cy+185,true);
        desenhar_texto_interface(_cx-132,_cy+144,"<",0.92);
        desenhar_texto_interface(_cx+132,_cy+144,">",0.92);
    }
    draw_roundrect(_cx-96,_cy+131,_cx+96,_cy+185,true);
    var _botao = _encaixe ? "Conferir" : (_frente ? "Virar carta" : "Copiar traço");
    desenhar_texto_ajustado_ui("E   " + _botao,_cx,_cy+145,170,0.85);
    draw_set_halign(fa_left);
    draw_set_color(c_white);
}

// Os botões usam as mesmas coordenadas no desenho e na leitura do mouse.
function capitulo_sobre_botao(_x) {
    var _mx = device_mouse_x_to_gui(0) - display_get_gui_width()/2;
    var _my = device_mouse_y_to_gui(0) - display_get_gui_height()/2;
    return point_in_rectangle(_mx,_my,_x-98,127,_x+98,180);
}

function capitulo_botao(_x, _texto) {
    var _cx = display_get_gui_width()/2 + _x, _cy = display_get_gui_height()/2;
    draw_set_color(capitulo_sobre_botao(_x) ? make_color_rgb(99,74,55) : make_color_rgb(60,46,39));
    draw_roundrect(_cx-98,_cy+127,_cx+98,_cy+180,false);
    draw_set_color(make_color_rgb(246,231,207));
    desenhar_texto_ajustado_ui(_texto,_cx,_cy+141,178,0.78);
}

function capitulo_registrar_toque(_longo) {
    var _indice = array_length(toques_sinos);
    array_push(toques_sinos, _longo);
    aviso_sinos = "";
    audio_play_sound(snd_sino_vila,1,false,0.68,0,_longo ? 0.68 : 1.45);
    if (_indice != 2) return;
    if (!toques_sinos[0] && !toques_sinos[1] && toques_sinos[2]) {
        historia_avancar(global.historia_etapa, EtapaVila.NomeRestaurado);
        titulo_historia = "As letras na pedra";
        texto_historia = "Os três sinos se calam. No sulco vazio, um nome volta a aparecer: Lia. Da torre vem o ruído de cartas sendo embaralhadas.";
        painel_historia = "local";
        mouse_liberado = false;
    } else {
        aviso_sinos = "O bronze se cala. A pedra continua lisa. Tente outro ritmo.";
        toques_sinos = [];
    }
}

function capitulo_processar_painel() {
    var _dt = min(delta_time/1000000, 0.1);
    var _clicou = mouse_check_button_pressed(mb_left);
    var _confirmou = keyboard_check_pressed(ord("E")) || keyboard_check_pressed(vk_enter);
    if (painel_historia == "escolha") {
        if (keyboard_check_pressed(vk_escape)) { trocar_sala_suave(rm_menu); return; }
        var _guiado = keyboard_check_pressed(ord("G")) || (_clicou && capitulo_sobre_botao(-115));
        var _livre = keyboard_check_pressed(ord("L")) || (_clicou && capitulo_sobre_botao(115));
        if (!_guiado && !_livre) return;
        caderno_definir_modo(_guiado);
        painel_historia = "";
        mouse_liberado = false;
        return;
    }
    if (keyboard_check_pressed(vk_escape)) {
        painel_historia = "";
        segurando_sino = false;
        mouse_liberado = false;
        return;
    }
    if (painel_historia == "sinos") {
        if (!segurando_sino) {
            if (!_confirmou && !(_clicou && capitulo_sobre_botao(0))) return;
            segurando_sino = true;
            tempo_ritmo = 0;
            aviso_sinos = "";
        }
        tempo_ritmo += _dt;
        if (keyboard_check(ord("E")) || keyboard_check(vk_enter) || mouse_check_button(mb_left)) return;
        segurando_sino = false;
        capitulo_registrar_toque(tempo_ritmo >= 0.42);
        return;
    }
    tempo_ritmo += _dt;
    if (painel_historia == "entrega") {
        if (_confirmou || (_clicou && capitulo_sobre_botao(0))) {
            painel_historia = "";
            mouse_liberado = false;
        }
        return;
    }
    // O terceiro golpe vibra por mais tempo. É possível rever a demonstração.
    if (golpes_bigorna < 3 && tempo_ritmo >= 0.25 + golpes_bigorna*0.55) {
        golpes_bigorna++;
        audio_play_sound(snd_metal_golpe,1,false,0.62,0,golpes_bigorna == 3 ? 0.60 : 1.55);
    }
    if (golpes_bigorna == 3 && tempo_ritmo >= 2.2) {
        historia_avancar(EtapaVila.TorreVisitada, EtapaVila.RitmoAprendido);
        if (_confirmou || (_clicou && capitulo_sobre_botao(0))) {
            tempo_ritmo = 0;
            golpes_bigorna = 0;
        }
    }
}

function capitulo_desenhar_painel() {
    var _cx = display_get_gui_width()/2, _cy = display_get_gui_height()/2;
    var _tinta = make_color_rgb(51,40,34);
    draw_set_color(c_black);
    draw_set_alpha(0.64);
    draw_rectangle(0,0,_cx*2,_cy*2,false);
    draw_set_alpha(1);
    draw_set_color(c_white);
    draw_sprite_stretched(spr_livro_pagina,0,_cx-358,_cy-224,716,448);
    draw_set_color(_tinta);
    draw_set_halign(fa_center);
    var _titulo = "", _legenda = "";
    switch (painel_historia) {
        case "escolha":
            _titulo = "Como quer usar seu caderno?";
            desenhar_texto_interface(_cx,_cy-76,"Guiado",1);
            desenhar_texto_interface(_cx,_cy-42,"O jogo anota as pistas e mostra seu próximo objetivo.",0.75);
            desenhar_texto_interface(_cx,_cy+4,"Livre",1);
            desenhar_texto_interface(_cx,_cy+38,"Você escreve suas deduções nas folhas de cada lugar.",0.75);
            _legenda = "Você pode mudar de ideia dentro do caderno.";
            capitulo_botao(-115,"G   Guiado");
            capitulo_botao(115,"L   Livre");
            break;
        case "bigorna":
            _titulo = "As marcas da bigorna";
            var _desde = tempo_ritmo - (0.25 + (golpes_bigorna-1)*0.55);
            var _duracao = golpes_bigorna == 3 ? 0.80 : 0.22;
            var _pulso = golpes_bigorna > 0 ? clamp(1-_desde/_duracao,0,1) : 0;
            var _altura = _cy - 95 + 51*_pulso;
            draw_set_color(make_color_rgb(63,54,48));
            draw_triangle(_cx-115,_cy-29,_cx-59,_cy-29,_cx-59,_cy-6,false);
            draw_rectangle(_cx-65,_cy-29,_cx+78,_cy-9,false);
            draw_rectangle(_cx-20,_cy-10,_cx+33,_cy+21,false);
            draw_rectangle(_cx-45,_cy+20,_cx+54,_cy+31,false);
            draw_line_width(_cx+8,_altura,_cx+98,_altura-25,8);
            draw_roundrect(_cx-14,_altura-17,_cx+21,_altura+15,false);
            var _marca_x = _cx-66;
            for (var _i=0; _i<golpes_bigorna; _i++) {
                var _comp = _i==2 ? 65 : 24;
                draw_line_width(_marca_x,_cy+58,_marca_x+_comp,_cy+58,4);
                _marca_x += _comp+12;
            }
            _legenda = "O ferreiro bate o metal antes de mergulhá-lo na água.";
            if (tempo_ritmo >= 2.2) capitulo_botao(0,"E   Ouvir de novo");
            break;
        case "sinos":
            _titulo = "Os três sinos";
            draw_set_color(c_white);
            draw_sprite_part_ext(spr_cemiterio_sinos,0,605,38,327,160,_cx-196,_cy-120,1.2,1.0,c_white,1);
            draw_set_color(_tinta);
            var _vez = array_length(toques_sinos);
            for (var _i=0; _i<3; _i++) {
                var _sx = _cx-112+_i*112;
                if (_i < _vez) desenhar_texto_interface(_sx,_cy+42,toques_sinos[_i] ? "Longo" : "Curto",0.75);
                else if (_i == _vez) {
                    draw_line_width(_sx-26,_cy+40,_sx+26,_cy+40,3);
                    desenhar_texto_interface(_sx,_cy+48,segurando_sino ? (tempo_ritmo >= 0.42 ? "Longo" : "Curto") : "Sua vez",0.71);
                }
            }
            _legenda = aviso_sinos != "" ? aviso_sinos : "Toque E para um som curto. Segure e solte para um longo.";
            capitulo_botao(0,"E   Tocar sino");
            break;
        case "entrega":
            _titulo = "A encomenda entregue";
            historia_desenhar_empunhadura(_cx-30,_cy-15);
            draw_set_color(_tinta);
            historia_desenhar_mao(_cx-30-70*max(0,1-tempo_ritmo),_cy-15,1);
            _legenda = "Lia fecha a mão na espada. O coveiro anota a entrega à luz do dia.";
            capitulo_botao(0,"E   Voltar à vila");
            break;
    }
    draw_set_color(_tinta);
    desenhar_texto_interface(_cx,_cy-184,_titulo,1.04);
    desenhar_texto_ajustado_ui(_legenda,_cx,_cy+88,625,0.78);
    if (painel_historia == "sinos" || painel_historia == "bigorna")
        desenhar_texto_interface(_cx+270,_cy-193,"Esc   Sair",0.60);
    draw_set_halign(fa_left);
    draw_set_color(c_white);
}

function sineiro_tocar_no_tabuleiro(_controle) {
    _controle.badaladas_sineiro++;
    var _longa = _controle.badaladas_sineiro == 3;
    audio_play_sound(snd_sino_vila,1,false,0.58,0,_longa ? 0.66 : 1.4);
    var _lane = _controle.fileira_sino;
    registrar_jogada_recente("inimigo", _longa ? "Terceira badalada: recolher tropas" : "Badalada curta", _lane);
    if (!_longa) return;
    // Recolhe pelo slot para que a criação de novas cartas na mão não altere a iteração.
    for (var _pos = 0; _pos < 5; _pos++) {
        var _slot = buscar_slot(_lane,_pos);
        if (!instance_exists(_slot) || !_slot.ocupado) continue;
        var _carta = _slot.carta_atual;
        if (!instance_exists(_carta) || _carta.morrendo || _carta.categoria != "tropa") continue;
        var _origem = _carta.funcao_dados_origem;
        if (_origem == noone) continue;
        if (_carta.dono == "inimigo") array_push(_controle.mao_inimigo,_origem);
        else comprar_carta_do_deck_por_funcao(_origem,_carta.x,_carta.y);
        descartar_itens_da_tropa(_carta.itens_equipados,_carta.dono);
        if (_controle.carta_menu_aberto == _carta) _controle.carta_menu_aberto = noone;
        if (_controle.tropa_selecionada == _carta) _controle.tropa_selecionada = noone;
        if (_controle.carta_preview == _carta) _controle.carta_preview = noone;
        _slot.ocupado = false;
        _slot.carta_atual = noone;
        instance_destroy(_carta);
    }
    _controle.badaladas_sineiro = 0;
    _controle.fileira_sino = (_lane+1) % 3;
}
