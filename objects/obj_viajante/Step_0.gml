andando = false;
if (transicao_sala_ativa()) exit;
var _interagir = keyboard_check_pressed(ord("E")) || keyboard_check_pressed(vk_enter);
var _caderno = keyboard_check_pressed(ord("C"));
if (painel_historia == "escolha" || painel_historia == "bigorna" || painel_historia == "sinos" || painel_historia == "entrega") {
    capitulo_processar_painel();
    exit;
}
if (painel_historia == "caderno") {
    caderno_processar_entrada();
    exit;
}
if (painel_historia == "carta" || painel_historia == "traco" || painel_historia == "encaixe") {
    historia_examinar_entrada();
    exit;
}
if (painel_historia != "") {
    if (_interagir || keyboard_check_pressed(vk_escape) || _caderno) {
        if (_interagir && oferecer_duelo) {
            global.modo_partida = (ponto_proximo == 2) ? "sineiro" : "coveiro";
            trocar_sala_suave(rm_jogo);
        }
        painel_historia = "";
        oferecer_duelo = false;
        mouse_liberado = false;
    }
    exit;
}
if (_caderno) {
    painel_historia = "caderno";
    if (global.historia_etapa > ultima_etapa_lida) pagina_caderno = global.historia_etapa;
    ultima_etapa_lida = global.historia_etapa;
    tocar_som_variado("painel_abrir", 0.25);
    exit;
}
if (keyboard_check_pressed(vk_escape)) {
    if (no_cemiterio) global.saindo_cemiterio = true;
    trocar_sala_suave(no_cemiterio ? rm_vila : rm_menu);
    exit;
}

var _dt = min(delta_time / 1000000, 0.05);
var _mx = mouse_x - x, _my = mouse_y - y;
var _olhar_y = _my + 90 * escala_viajante;
if (point_distance(0, 0, _mx, _olhar_y) > 7) {
    if (abs(_mx) > 5) lado = sign(_mx);
    if (abs(_olhar_y) > 5) de_costas = _olhar_y < 0;
}

var _dx = (keyboard_check(ord("D")) || keyboard_check(vk_right))
    - (keyboard_check(ord("A")) || keyboard_check(vk_left));
var _dy = (keyboard_check(ord("S")) || keyboard_check(vk_down))
    - (keyboard_check(ord("W")) || keyboard_check(vk_up));
var _passo = 248 * _dt;
// O chão em três quartos comprime o deslocamento vertical.
var _projecao = 0.70;
if (!mouse_check_button(mb_left)) mouse_liberado = true;
if (_dx == 0 && _dy == 0 && mouse_liberado && mouse_check_button(mb_left)) {
    var _dist = point_distance(0, 0, _mx, _my / _projecao);
    if (_dist > 6) {
        _dx = _mx;
        _dy = _my / _projecao;
        _passo = min(_passo, _dist - 5);
    }
}
var _distancia = point_distance(0, 0, _dx, _dy);
var _antes_x = x, _antes_y = y;
if (_distancia > 0) {
    var _novo_x = clamp(x + _dx / _distancia * _passo, 26, room_width - 26);
    var _novo_y = y + _dy / _distancia * _passo * _projecao;
    if (limite_norte(_novo_x) <= max(y, _novo_y) + 1) x = _novo_x;
    var _sul = (no_cemiterio && abs(x-768) > 136) ? 825 : room_height-18;
    y = clamp(_novo_y, limite_norte(x), _sul);
}
var _avanco_x = x - _antes_x;
var _avanco_y = (y - _antes_y) / _projecao;
var _percurso = point_distance(0, 0, _avanco_x, _avanco_y);
andando = _percurso > 0;
if (andando) {
    // As poses olham em três quartos. Ao recuar, percorrem o ciclo no sentido contrário.
    var _sentido = (_avanco_x * lado * 0.55 + _avanco_y * (de_costas ? -1 : 1) < 0) ? -1 : 1;
    passada = frac(1 + passada + _sentido * _percurso / 146);
}
escala_viajante = lerp(0.45, 0.62, clamp((y-235) / (room_height-235), 0, 1));

// A câmera acompanha os pés e antecipa um pouco a direção do olhar.
var _cx = camera_get_view_x(camara), _cy = camera_get_view_y(camara);
var _alvo_x = clamp(x - largura_vista / 2 + clamp(_mx * 0.12, -48, 48), 0, room_width - largura_vista);
var _alvo_y = clamp(y - altura_vista * 0.62 + clamp(_olhar_y * 0.09, -25, 25), 0, room_height - altura_vista);
var _seguir = 1 - exp(-7 * _dt);
camera_set_view_pos(camara, lerp(_cx, _alvo_x, _seguir), lerp(_cy, _alvo_y, _seguir));

ponto_proximo = -1;
for (var _i = 0; _i < array_length(pontos_vila); _i++) {
    var _ponto = pontos_vila[_i];
    if (point_distance(x, y, _ponto.x, _ponto.y) <= 94) {
        ponto_proximo = _i;
        break;
    }
}
if (_interagir && ponto_proximo >= 0) {
    painel_historia = "local";
    titulo_historia = pontos_vila[ponto_proximo].nome;
    if (no_cemiterio) {
        if (ponto_proximo == 1) {
            global.saindo_cemiterio = true;
            trocar_sala_suave(rm_vila);
        } else if (global.historia_etapa < EtapaVila.NomeRestaurado) {
            painel_historia = "sinos";
            toques_sinos = [];
            segurando_sino = false;
            aviso_sinos = "";
        } else texto_historia = "Lia. As letras gravadas continuam legíveis.";
        exit;
    }
    switch (ponto_proximo) {
        case 0:
            if (global.historia_etapa >= EtapaVila.SineiroVencido) {
                historia_avancar(EtapaVila.SineiroVencido, EtapaVila.EspadaEntregue);
                painel_historia = "entrega";
                tempo_ritmo = 0;
            } else if (global.historia_etapa == EtapaVila.TorreVisitada || global.historia_etapa == EtapaVila.RitmoAprendido) {
                painel_historia = "bigorna";
                tempo_ritmo = 0;
                golpes_bigorna = 0;
            } else if (global.historia_etapa == EtapaVila.Lembranca) {
                comparando_espada = true;
                aviso_comparacao = "";
                pagina_caderno = EtapaVila.Oficina;
                painel_historia = "caderno";
                tocar_som_variado("painel_abrir", 0.25);
            } else if (global.historia_etapa >= EtapaVila.EncomendaReconhecida) {
                texto_historia = global.historia_etapa == EtapaVila.EncomendaReconhecida
                    ? "A espada repousa no balcão. A plaquinha da irmã do ferreiro segue com você."
                    : "A espada repousa no balcão. O ferreiro deixou um lugar livre para a irmã junto à forja.";
            } else {
                historia_avancar(EtapaVila.Oficina, EtapaVila.Coveiro);
                texto_historia = "O ferreiro guardou uma espada cuja dona já não consegue lembrar. A empunhadura acomoda um dedo mínimo dobrado. Ele entrega a espada para que você a mostre ao coveiro.";
            }
            break;
        case 1:
            if (global.historia_etapa >= EtapaVila.TorreVisitada) {
                trocar_sala_suave(rm_cemiterio);
            } else if (global.historia_etapa == EtapaVila.Oficina) {
                texto_historia = "Uma das lápides está lisa onde deveria haver um nome. Do outro lado do portão, o coveiro embaralha as cartas.";
            } else if (global.historia_etapa == EtapaVila.Coveiro) {
                texto_historia = "O coveiro examina a empunhadura e abre o baralho. Quando põe uma tropa em campo, às vezes lembra de quem a desenhou. Há um lugar à mesa.";
                if (global.historia_carta != "") painel_historia = "carta";
                else oferecer_duelo = true;
            } else if (historia_avancar(EtapaVila.EncomendaReconhecida, EtapaVila.PlacaEntregue)) {
                titulo_historia = "A lápide raspada";
                texto_historia = "A plaquinha cabe na marca clara da pedra. Quando você tira a mão, o sino da torre bate uma vez. O coveiro para de embaralhar.";
                audio_play_sound(snd_sino_vila, 1, false);
            } else if (global.historia_etapa >= EtapaVila.PlacaEntregue) {
                texto_historia = "A plaquinha ficou junto à lápide. Ainda se lê a dedicatória do ferreiro.";
            } else {
                texto_historia = "O coveiro guardou o desenho da mão entre as páginas do caderno.";
            }
            break;
        case 2:
            if (global.historia_etapa == EtapaVila.NomeRestaurado) {
                titulo_historia = "A mesa do Sineiro";
                texto_historia = "Um sino pende sobre uma fileira. Ao fim de cada turno do Sineiro, ele toca. No terceiro toque, as tropas dessa fileira voltam às mãos de seus donos, na forma original. Os itens equipados vão para o descarte.";
                oferecer_duelo = true;
            } else if (global.historia_etapa >= EtapaVila.SineiroVencido) {
                texto_historia = "O sino está quieto. Pela janela se vê fumaça subindo da oficina.";
            } else if (historia_avancar(EtapaVila.PlacaEntregue, EtapaVila.TorreVisitada)
                || global.historia_etapa == EtapaVila.TorreVisitada) {
                texto_historia = "Lá em cima, a corda do sino termina num corte. A ponta caída no chão ainda está coberta de pó. Ninguém a puxou.";
            } else texto_historia = "Falta uma lasca na boca do sino. Da escada da torre se vê a lápide raspada, logo atrás do portão.";
            break;
    }
}
