/// Infraestrutura do lobby online KARTHA (Colyseus).

function online_carregar_endpoint() {
    ini_open("kartha_online.ini");
    var _endpoint = ini_read_string("online", "servidor", "wss://doily-pointy-nurture.ngrok-free.dev");
    ini_close();
    return _endpoint;
}

function online_salvar_endpoint(_endpoint) {
    var _valor = string_trim(_endpoint);
    if (_valor == "") return;
    ini_open("kartha_online.ini");
    ini_write_string("online", "servidor", _valor);
    ini_close();
}

function online_inicializar() {
    if (variable_global_exists("online_inicializado")) return;
    global.online_inicializado = true;
    global.online_sync_pendente = false;
    global.online_sync_proxima = 0;
    global.online_sync_mao = -1;
    global.online_json_parcial = undefined;
    global.online_reabrir_lobby = false;
    global.net_client = 0;
    global.net_room = 0;
    global.net_connected = false;
    global.net_room_id = "";
    global.net_session_id = "";
    global.online_status = "desconectado";
    global.online_erro = "";
    global.online_nome = "Jogador";
    global.online_nome_jogador = "Jogador";
    global.online_nome_inimigo = "Inimigo";
    global.online_nomes_assentos = ["Jogador 1", "Jogador 2"];
    global.online_assento = -1;
    global.online_fase = "waiting";
    global.online_iniciativa = [-1, -1];
    global.online_vencedor_iniciativa = -1;
    global.online_primeiro = -1;
    global.online_seed = 0;
    global.online_revisao = 0;
    global.online_mao_privada = [];
    global.online_ultima_nao_tropa = "";
    global.online_armadilhas_privadas = [];
    global.online_efeitos_privados = [];
    global.online_estado_publico = noone;
    global.online_escolha = noone;
    global.online_deck_count = array_length(online_catalogo_ids()) * COPIAS_POR_CARTA;
    global.online_descarte_privado = [];
    global.online_mao_pendente = false;
    global.online_revanche_solicitada = false;
    global.online_animacoes_pendentes = [];
    global.online_estado_publico_pendente = noone;
    global.online_atraso_visual_frames = 0;
    global.online_criou_sala = false;
}

function online_ativo() {
    return variable_global_exists("net_connected") && global.net_connected
        && variable_global_exists("net_room") && global.net_room != 0;
}

function online_preparar_atraso_visual(_mensagem) {
    if (!is_struct(_mensagem) || !is_struct(_mensagem.payload)) return;
    var _dados = _mensagem.payload;
    var _frames = 0;
    if (_mensagem.kind == "attack") {
        var _qtd = variable_struct_exists(_dados, "damageRolls") && is_array(_dados.damageRolls) ? array_length(_dados.damageRolls) : 0;
        _frames = 260 + _qtd * 80;
        if (variable_struct_exists(_dados, "counter") && is_struct(_dados.counter)) _frames += 500;
    } else if (_mensagem.kind == "choose_critical") {
        var _qtd_crit = variable_struct_exists(_dados, "damageRolls") && is_array(_dados.damageRolls) ? array_length(_dados.damageRolls) : 0;
        _frames = 230 + _qtd_crit * 80;
        if (variable_struct_exists(_dados, "followUp") && is_struct(_dados.followUp)) _frames += 480;
    } else if (_mensagem.kind == "use_ability") _frames = 680;
    else if (_mensagem.kind == "play_spell" || _mensagem.kind == "activate_trap") _frames = 230;
    else if (_mensagem.kind == "end_turn") {
        var _qtd_artilharia = variable_struct_exists(_dados, "artillery") && is_array(_dados.artillery)
            ? array_length(_dados.artillery) : 0;
        var _qtd_condicoes = variable_struct_exists(_dados, "conditionEvents") && is_array(_dados.conditionEvents)
            ? array_length(_dados.conditionEvents) : 0;
        var _qtd_sono = variable_struct_exists(_dados, "sleepEvents") && is_array(_dados.sleepEvents) ? array_length(_dados.sleepEvents) : 0;
        var _qtd_loucura = variable_struct_exists(_dados, "madnessEvents") && is_array(_dados.madnessEvents) ? array_length(_dados.madnessEvents) : 0;
        _frames = 190 + _qtd_artilharia * 120 + _qtd_condicoes * 45 + _qtd_sono * 120 + _qtd_loucura * 190;
    }
    if (variable_struct_exists(_dados, "passiveEvents") && is_array(_dados.passiveEvents))
        _frames += array_length(_dados.passiveEvents) * 70;
    global.online_atraso_visual_frames = max(global.online_atraso_visual_frames, _frames);
}

function online_aplicar_estado_visual(_dados) {
    if (!is_struct(_dados) || !instance_exists(obj_controlador)) return;
    online_aplicar_estado_publico(_dados);
    if (array_length(global.online_animacoes_pendentes) > 0) {
        for (var _ap = 0; _ap < array_length(global.online_animacoes_pendentes); _ap++)
            online_animar_confirmacao(global.online_animacoes_pendentes[_ap]);
        global.online_animacoes_pendentes = [];
    }
}

function online_atualizar_atraso_visual() {
    if (!variable_global_exists("online_atraso_visual_frames")) return;
    if (global.online_atraso_visual_frames > 0) global.online_atraso_visual_frames -= 1;
    if (global.online_atraso_visual_frames > 0 || !instance_exists(obj_controlador)
        || obj_controlador.rolagens_pendentes > 0 || apresentacao_tem_pendencias() || !is_struct(global.online_estado_publico_pendente)) return;
    var _estado = global.online_estado_publico_pendente;
    global.online_estado_publico_pendente = noone;
    online_aplicar_estado_visual(_estado);
}

function online_perspectiva_invertida() {
    return variable_global_exists("online_assento") && global.online_assento == 1;
}

function online_lado_do_assento(_assento) {
    if (!variable_global_exists("online_assento") || global.online_assento < 0)
        return (_assento == 0) ? "jogador" : "inimigo";
    return (_assento == global.online_assento) ? "jogador" : "inimigo";
}

function online_assento_do_lado(_dono) {
    if (!variable_global_exists("online_assento") || global.online_assento < 0)
        return (_dono == "jogador") ? 0 : 1;
    return (_dono == "jogador") ? global.online_assento : 1 - global.online_assento;
}

function online_lane_local(_lane_servidor) {
    return online_perspectiva_invertida() ? 2 - _lane_servidor : _lane_servidor;
}

function online_posicao_local(_posicao_servidor) {
    return online_perspectiva_invertida() ? 4 - _posicao_servidor : _posicao_servidor;
}

function online_lane_servidor(_lane_local) {
    return online_perspectiva_invertida() ? 2 - _lane_local : _lane_local;
}

function online_posicao_servidor(_posicao_local) {
    return online_perspectiva_invertida() ? 4 - _posicao_local : _posicao_local;
}

function online_lado_local() {
    return "jogador";
}

function online_atualizar_nomes(_jogadores) {
    if (!is_array(_jogadores)) return;
    for (var i = 0; i < array_length(_jogadores); i++) {
        var _registro_nome = _jogadores[i];
        if (!variable_struct_exists(_registro_nome, "seat")) continue;
        var _nome = variable_struct_exists(_registro_nome, "name") ? string_trim(string(_registro_nome.name)) : "";
        if (_nome == "") _nome = "Jogador " + string(_registro_nome.seat + 1);
        if (_registro_nome.seat >= 0 && _registro_nome.seat < 2) global.online_nomes_assentos[_registro_nome.seat] = _nome;
        if (online_lado_do_assento(_registro_nome.seat) == "jogador") global.online_nome_jogador = _nome;
        else global.online_nome_inimigo = _nome;
    }
}
function online_copiar_codigo_sala() {
    if (!variable_global_exists("net_room_id") || string_trim(global.net_room_id) == "") return false;
    var _codigo = string_trim(global.net_room_id);
    if (os_type == os_linux) {
        if (!kartha_clipboard_write(_codigo)) {
            if (instance_exists(obj_menu)) obj_menu.online_copiado_timer = 0;
            global.online_erro = "Falha ao copiar o código da sala.";
            return false;
        }
    } else clipboard_set_text(_codigo);
    global.online_erro = "";
    if (instance_exists(obj_menu)) obj_menu.online_copiado_timer = 120;
    return true;
}

function online_ler_area_transferencia() {
    return os_type == os_linux ? kartha_clipboard_read() : clipboard_get_text();
}

function online_colar_codigo_sala() {
    var _codigo_colado = string_trim(online_ler_area_transferencia());
    _codigo_colado = string_replace_all(_codigo_colado, "\r", "");
    var _quebra_codigo = string_pos("\n", _codigo_colado);
    if (_quebra_codigo > 0) _codigo_colado = string_copy(_codigo_colado, 1, _quebra_codigo - 1);
    return string_copy(string_trim(_codigo_colado), 1, 64);
}


// As mensagens de uma sala chegam em ordem. Ao perder uma parte, peça os dois estados.
function online_marcar_ressincronizacao() {
    global.online_json_parcial = undefined;
    global.online_sync_pendente = true;
    global.online_sync_mao = -1;
}

function online_verificar_sincronizacao() {
    if (!online_ativo()) return;
    if (is_struct(global.online_json_parcial) && current_time >= global.online_json_parcial.expira)
        online_marcar_ressincronizacao();
    if (global.online_sync_pendente && current_time >= global.online_sync_proxima) {
        global.online_sync_proxima = current_time + 3000;
        colyseus_send(global.net_room, "request_private_state", {});
    }
}

function online_aviso_conexao() {
    if (global.online_status == "reconectando") return "Reconectando à sala...";
    if (global.online_sync_pendente) return "Sincronizando a mão e a mesa...";
    var _estado = global.online_estado_publico;
    if (is_struct(_estado) && _estado.phase != "finished") {
        for (var i = 0; i < array_length(_estado.players); i++) {
            var _p = _estado.players[i];
            if (_p.seat != global.online_assento && _p[$ "connected"] == false)
                return "Aguardando o adversário reconectar...";
        }
    }
    return "";
}

function online_aviso_escolha() {
    var _escolha = global.online_escolha;
    if (!is_struct(_escolha) || _escolha.seat == global.online_assento
        || global.online_fase != "playing" || online_aviso_conexao() != "") return "";
    switch (_escolha.kind) {
        case "mitosis": return "Adversário escolhe a casa do Slimet";
        case "critical": return "Adversário escolhe o dano crítico";
        case "magnet": return "Adversário escolhe um equipamento";
        case "dice": return "Adversário escolhe o resultado do dado";
        case "veil": return "Adversário resolve a Visão do Véu";
    }
    return "";
}

function online_limpar_escolhas_de_rede() {
    global.online_escolha = noone;
    if (instance_exists(obj_controlador)) {
        obj_controlador.ui_modal.visao_veu_ativa = false;
        obj_controlador.ui_modal.critico_escolha_ativa = false;
        obj_controlador.ui_modal.mitose_selecao_ativa = false;
        obj_controlador.ui_modal.maquina_ima_escolha_ativa = false;
        obj_controlador.ui_modal.dados_manipulados_escolha_ativa = false;
        obj_controlador.dados_manipulados_escolhas = [];
        obj_controlador.maquina_ima_pendencias = [];
    }
}

function online_configurar_callbacks(_sala) {
    global.online_sync_pendente = false;
    global.online_sync_proxima = 0;
    global.online_sync_mao = -1;
    global.online_json_parcial = undefined;
    colyseus_on_error(_sala, function(_codigo, _mensagem) {
        global.online_status = "erro";
        global.online_erro = "Não foi possível conectar: " + string(_mensagem);
        global.net_connected = false;
    });

    colyseus_on_drop(_sala, function(_codigo, _motivo) {
        online_marcar_ressincronizacao();
        global.net_connected = false;
        global.online_status = "reconectando";
        global.online_erro = "Conexão perdida. Tentando voltar...";
    });

    colyseus_on_reconnect(_sala, function() {
        global.net_connected = true;
        global.online_status = "na_sala";
        global.online_erro = "";
        online_marcar_ressincronizacao();
        global.online_sync_proxima = current_time + 3000;
        online_limpar_escolhas_de_rede();
    });

    colyseus_on_leave(_sala, function(_codigo, _motivo) {
        global.net_connected = false;
        global.online_status = "desconectado";
        if (_codigo != 1000) global.online_erro = "Você saiu da sala: " + string(_motivo);
    });

    colyseus_on_join(_sala, function(_ref) {
        global.net_connected = true;
        global.net_room_id = colyseus_room_get_id(_ref);
        global.net_session_id = colyseus_room_get_session_id(_ref);
        global.online_status = "na_sala";
        global.online_erro = "";
        if (global.online_criou_sala) online_copiar_codigo_sala();
        colyseus_send(_ref, "ready", json_stringify({ name: global.online_nome }));
    });

    colyseus_on_message(_sala, function(_ref, _tipo, _dados) {
        if (_ref != global.net_room) return;
        if (_tipo == "json_part") {
            if (!is_struct(_dados) || !is_string(_dados[$ "type"]) || !is_string(_dados[$ "text"])
                || !is_real(_dados[$ "index"]) || !is_bool(_dados[$ "last"])) {
                online_marcar_ressincronizacao();
                return;
            }
            if (_dados.index == 0 && is_struct(global.online_json_parcial)) online_marcar_ressincronizacao();
            if (_dados.index == 0) global.online_json_parcial = { tipo: _dados.type, partes: [], expira: 0 };
            var _parcial = global.online_json_parcial;
            if (!is_struct(_parcial) || _parcial.tipo != _dados.type || array_length(_parcial.partes) != _dados.index) {
                online_marcar_ressincronizacao();
                return;
            }
            _parcial.expira = current_time + 3000;
            array_push(_parcial.partes, _dados.text);
            if (!_dados.last) return;
            _tipo = _parcial.tipo;
            _dados = string_concat_ext(_parcial.partes);
        } else if (is_struct(global.online_json_parcial)) online_marcar_ressincronizacao();
        global.online_json_parcial = undefined;
        if (is_string(_dados)) {
            try { _dados = json_parse(_dados); }
            catch (_erro_json) {
                online_marcar_ressincronizacao();
                show_debug_message("Mensagem online com JSON incompleto ou inválido (" + string(_tipo) + ").");
                return;
            }
        }
        if (!is_struct(_dados)) { online_marcar_ressincronizacao(); return; }
        switch (_tipo) {
            case "seat":
                global.online_assento = _dados.seat;
                global.net_room_id = _dados.roomId;
                global.online_seed = _dados.seed;
                break;
            case "initial_drawn":
                if (variable_struct_exists(_dados, "revision")) global.online_revisao = _dados.revision;
                break;
            case "match_ready":
                global.online_fase = "playing";
                global.online_primeiro = _dados.currentPlayer;
                if (variable_struct_exists(_dados, "revision")) global.online_revisao = _dados.revision;
                break;
            case "initiative_started":
                global.online_fase = "initiative";
                global.online_vencedor_iniciativa = -1;
                global.online_iniciativa = [-1, -1];
                if (variable_struct_exists(_dados, "revision")) global.online_revisao = _dados.revision;
                break;
            case "initiative_finished":
                global.online_fase = "choose_first";
                global.online_vencedor_iniciativa = _dados.winner;
                if (variable_struct_exists(_dados, "revision")) global.online_revisao = _dados.revision;
                break;
            case "initiative_result":
                global.online_iniciativa[_dados.seat] = _dados.value;
                break;
            case "initiative_tie":
                global.online_iniciativa = [-1, -1];
                global.online_vencedor_iniciativa = -1;
                global.online_fase = "initiative";
                break;
            case "veil_options":
                if (instance_exists(obj_controlador)) {
                    var _origem_veu_online = online_encontrar_carta_campo(_dados.cardId);
                    if (instance_exists(_origem_veu_online)) {
                        obj_controlador.ui_modal.visao_veu_opcoes = [];
                        for (var _vo = 0; _vo < array_length(_dados.cards); _vo++) {
                            var _vc = _dados.cards[_vo];
                            array_push(obj_controlador.ui_modal.visao_veu_opcoes, {
                                nome: _vc.name,
                                armadilha: _vc.category == "armadilha",
                                online_instance_id: _vc.instanceId
                            });
                        }
                        obj_controlador.ui_modal.visao_veu_origem = _origem_veu_online;
                        obj_controlador.visao_veu_revelacao_timer = 0;
                        obj_controlador.ui_modal.visao_veu_ativa = true;
                        obj_controlador.carta_menu_aberto = noone;
                    }
                }
                break;
            case "magnet_choice":
                if (instance_exists(obj_controlador)) {
                    var _itens_ima_online = [];
                    for (var _im = 0; _im < array_length(_dados.items); _im++) {
                        var _registro_ima = _dados.items[_im];
                        var _funcao_ima = online_funcao_carta_por_id(_registro_ima.definitionId);
                        if (_funcao_ima == noone) continue;
                        var _dados_ima = _funcao_ima();
                        var _item_ima = criar_dados_item_equipado(
                            _dados_ima.nome,
                            variable_struct_exists(_dados_ima, "sprite_carta") ? _dados_ima.sprite_carta : noone,
                            _funcao_ima,
                            variable_struct_exists(_dados_ima, "bonus_mod_dano") ? _dados_ima.bonus_mod_dano : 0,
                            variable_struct_exists(_dados_ima, "bonus_defesa") ? _dados_ima.bonus_defesa : 0,
                            variable_struct_exists(_dados_ima, "sobrescreve_dado_dano") ? _dados_ima.sobrescreve_dado_dano : 0,
                            variable_struct_exists(_dados_ima, "sobrescreve_mod_dano") ? _dados_ima.sobrescreve_mod_dano : 0,
                            variable_struct_exists(_dados_ima, "efeito_item") ? _dados_ima.efeito_item : "",
                            variable_struct_exists(_dados_ima, "sinergias") ? _dados_ima.sinergias : []
                        );
                        _item_ima.online_definition_id = _registro_ima.definitionId;
                        _item_ima.online_index = _registro_ima.index;
                        array_push(_itens_ima_online, _item_ima);
                    }
                    array_push(obj_controlador.maquina_ima_pendencias, { itens: _itens_ima_online,
                        x: room_width / 2, y: room_height / 2, dono: online_lado_local(), online: true });
                }
                break;
            case "mitosis_choice":
                if (instance_exists(obj_controlador)) {
                    obj_controlador.ui_modal.mitose_slots_pendentes = [];
                    for (var _mc = 0; _mc < array_length(_dados.candidates); _mc++) {
                        var _slot_mc = buscar_slot(online_lane_local(_dados.candidates[_mc].lane), online_posicao_local(_dados.candidates[_mc].position));
                        if (_slot_mc != noone) array_push(obj_controlador.ui_modal.mitose_slots_pendentes, _slot_mc);
                    }
                    obj_controlador.ui_modal.mitose_dados_pendentes = criar_dados_slimet();
                    obj_controlador.ui_modal.mitose_dono_pendente = online_lado_local();
                    obj_controlador.ui_modal.mitose_selecao_ativa = array_length(obj_controlador.ui_modal.mitose_slots_pendentes) > 0;
                }
                break;

            case "critical_choice":
                if (instance_exists(obj_controlador)) {
                    obj_controlador.ui_modal.critico_contexto = {
                        atacante: online_encontrar_carta_campo(_dados.cardId),
                        defensor: variable_struct_exists(_dados, "targetId") ? online_encontrar_carta_campo(_dados.targetId) : noone,
                        qtd_usada: _dados.dice, dado_usado: _dados.die, online: true
                    };
                    obj_controlador.ui_modal.critico_escolha_ativa = true;
                }
                break;
            case "manipulated_roll_choice":
                if (instance_exists(obj_controlador)) {
                    array_push(obj_controlador.dados_manipulados_escolhas, {
                        original: _dados.natural, alternativo: _dados.fixed, callback: noone, online: true
                    });
                }
                break;

            case "sync_begin":
                online_limpar_escolhas_de_rede();
                break;
            case "private_state":
                if (!is_array(_dados[$ "hand"]) || !is_real(_dados[$ "deckCount"]) || !is_real(_dados[$ "revision"])) {
                    online_marcar_ressincronizacao();
                    return;
                }
                if (global.online_sync_pendente) global.online_sync_mao = _dados.revision;
                global.online_mao_privada = _dados.hand;
                global.online_armadilhas_privadas = variable_struct_exists(_dados, "activeTraps") && is_array(_dados.activeTraps) ? _dados.activeTraps : [];
                global.online_efeitos_privados = variable_struct_exists(_dados, "activeEffects") && is_array(_dados.activeEffects) ? _dados.activeEffects : [];
                global.online_ultima_nao_tropa = variable_struct_exists(_dados, "lastNonTroopDefinitionId")
                    ? _dados.lastNonTroopDefinitionId : "";
                global.online_mao_pendente = true;
                global.online_deck_count = _dados.deckCount;
                global.online_descarte_privado = variable_struct_exists(_dados, "discard") && is_array(_dados.discard) ? _dados.discard : [];
                global.online_revisao = _dados.revision;
                if (!global.online_sync_pendente && instance_exists(obj_controlador)) online_reconstruir_mao_privada();
                break;
            case "public_state":
                if (!is_array(_dados[$ "players"]) || !is_array(_dados[$ "cards"]) || !is_real(_dados[$ "revision"])
                    || !is_string(_dados[$ "phase"]) || !is_real(_dados[$ "currentPlayer"]) || !is_real(_dados[$ "turnNumber"])) {
                    online_marcar_ressincronizacao();
                    return;
                }
                if (global.online_sync_pendente) {
                    if (global.online_sync_mao != _dados.revision) return;
                    _dados.ressincronizado = true;
                    global.online_sync_pendente = false;
                }
                online_atualizar_nomes(_dados.players);
                global.online_escolha = _dados[$ "choice"];
                global.online_estado_publico = _dados;
                global.online_revisao = _dados.revision;
                if (instance_exists(obj_controlador)) {
                    if (global.online_mao_pendente) online_reconstruir_mao_privada();
                    if (global.online_atraso_visual_frames > 0 || obj_controlador.rolagens_pendentes > 0 || apresentacao_tem_pendencias())
                        global.online_estado_publico_pendente = _dados;
                    else online_aplicar_estado_visual(_dados);
                }
                break;
            case "match_started":
                global.online_primeiro = _dados.currentPlayer;
                global.online_seed = _dados.seed;
                global.modo_partida = "online";
                random_set_seed(global.online_seed);
                trocar_sala_suave(rm_jogo);
                break;
            case "rematch_status":
                global.online_revanche_solicitada = false;
                if (variable_struct_exists(_dados, "seats") && is_array(_dados.seats)) {
                    for (var _rv = 0; _rv < array_length(_dados.seats); _rv++)
                        if (_dados.seats[_rv] == global.online_assento) global.online_revanche_solicitada = true;
                }
                break;
            case "rematch_started":
                global.online_revanche_solicitada = false;
                global.online_fase = "initiative";
                global.online_iniciativa = [-1, -1];
                global.online_vencedor_iniciativa = -1;
                global.online_primeiro = -1;
                global.online_estado_publico = noone;
                global.online_escolha = noone;
                global.online_estado_publico_pendente = noone;
                global.online_atraso_visual_frames = 0;
                // match_started reinicia a mesa para comprar as novas mãos.
                break;
            case "choice_status":
                global.online_escolha = _dados[$ "choice"];
                break;
            case "action_confirmed":
                global.online_escolha = _dados[$ "choice"];
                global.online_revisao = _dados.revision;
                if (instance_exists(obj_controlador)) obj_controlador.online_acao_pagamento = _dados;
                var _adiar_animacao = _dados.kind == "play_troop" || _dados.kind == "play_construction" || _dados.kind == "evolve_troop" || _dados.kind == "choose_mitosis";
                if (_adiar_animacao) array_push(global.online_animacoes_pendentes, _dados);
                else {
                    online_preparar_atraso_visual(_dados);
                    online_animar_confirmacao(_dados);
                }
                break;
            case "action_rejected":
                global.online_revisao = _dados.revision;
                if (instance_exists(obj_controlador)) obj_controlador.online_aguardando_turno = false;
                global.online_erro = online_mensagem_erro(_dados.reason);
                if (instance_exists(obj_controlador)) mostrar_aviso_regra(global.online_erro);
                if (_dados.reason == "revisao") online_marcar_ressincronizacao();
                break;
        }
    });

    colyseus_on_state_change(_sala, function(_ref) {
        var _estado = colyseus_room_get_state(_ref);
        if (is_struct(_estado)) {
            global.online_fase = colyseus_schema_get(_estado, "phase");
            global.online_vencedor_iniciativa = colyseus_schema_get(_estado, "initiativeWinner");
            global.online_primeiro = colyseus_schema_get(_estado, "currentPlayer");
            global.online_revisao = max(global.online_revisao, colyseus_schema_get(_estado, "revision"));
        }
    });
}

function online_solicitar_revanche() {
    if (!online_ativo() || global.online_fase != "finished" || global.online_revanche_solicitada) return false;
    global.online_revanche_solicitada = true;
    colyseus_send(global.net_room, "rematch", {});
    return true;
}

function online_conectar(_criar, _codigo, _nome, _endpoint = "wss://doily-pointy-nurture.ngrok-free.dev") {
    online_inicializar();
    if (!colyseus_is_ready()) {
        global.online_status = "erro";
        global.online_erro = "Não foi possível carregar o módulo online.";
        return false;
    }
    if (global.net_room != 0) online_desconectar();
    global.online_nome = (string_length(string_trim(_nome)) > 0) ? string_trim(_nome) : "Jogador";
    global.online_nome_jogador = global.online_nome;
    global.online_nome_inimigo = "Inimigo";
    global.online_status = "conectando";
    global.online_estado_publico = noone;
    global.online_escolha = noone;
    global.online_mao_privada = [];
    global.online_ultima_nao_tropa = "";
    global.online_armadilhas_privadas = [];
    global.online_efeitos_privados = [];
    global.online_revanche_solicitada = false;
    global.online_animacoes_pendentes = [];
    global.online_estado_publico_pendente = noone;
    global.online_atraso_visual_frames = 0;
    global.online_erro = "";
    global.online_assento = -1;
    global.online_revisao = 0;
    global.online_fase = "waiting";
    global.online_iniciativa = [-1, -1];
    global.online_criou_sala = _criar;
    global.net_client = colyseus_client_create(_endpoint);
    global.net_room = _criar
        ? colyseus_client_create_room(global.net_client, "kartha", { name: global.online_nome })
        : colyseus_client_join_by_id(global.net_client, string_trim(_codigo), { name: global.online_nome });
    online_configurar_callbacks(global.net_room);
    return true;
}

function online_pode_enviar_jogada() {
    return online_ativo() && !global.online_sync_pendente;
}

function online_comprar_mao_inicial() {
    if (!online_pode_enviar_jogada() || global.online_fase != "drawing") return false;
    colyseus_send(global.net_room, "draw_initial", {});
    return true;
}

function online_rolar_iniciativa() {
    if (online_pode_enviar_jogada() && global.online_fase == "initiative"
        && global.online_assento >= 0 && global.online_iniciativa[global.online_assento] < 0) {
        colyseus_send(global.net_room, "roll_initiative", {});
    }
}

function online_escolher_primeiro(_assento) {
    if (online_pode_enviar_jogada() && global.online_fase == "choose_first"
        && global.online_vencedor_iniciativa == global.online_assento) {
        colyseus_send(global.net_room, "choose_first", { seat: _assento });
    }
}

function online_aguarda_animacao() {
    return variable_global_exists("online_atraso_visual_frames")
        && (global.online_atraso_visual_frames > 0 || is_struct(global.online_estado_publico_pendente));
}

function online_enviar_acao(_tipo, _dados = {}) {
    if (online_perspectiva_invertida()) {
        if (variable_struct_exists(_dados, "lane")) _dados.lane = online_lane_servidor(_dados.lane);
        if (variable_struct_exists(_dados, "position")) _dados.position = online_posicao_servidor(_dados.position);
    }
    if (!online_pode_enviar_jogada()) return false;
    if (_tipo != "choose_critical" && online_aguarda_animacao()) {
        if (instance_exists(obj_controlador)) mostrar_aviso_regra("Aguarde a animação terminar");
        return false;
    }
    colyseus_send(global.net_room, "action", json_stringify({
        kind: _tipo, payload: _dados, revision: global.online_revisao
    }));
    return true;
}

function online_desconectar() {
    if (variable_global_exists("net_room") && global.net_room != 0) {
        colyseus_room_leave(global.net_room);
        colyseus_room_free(global.net_room);
    }
    if (variable_global_exists("net_client") && global.net_client != 0) colyseus_client_free(global.net_client);
    global.net_room = 0;
    global.net_client = 0;
    global.net_connected = false;
    global.online_status = "desconectado";
    global.online_estado_publico_pendente = noone;
    global.online_atraso_visual_frames = 0;
}

function online_catalogo_ids() {
    return [
        "esquilo","lobo","urso","slime","slimet","mimic","olho_demonio","mago_sombra","gato_mago","goblin",
        "hollow_jack","esqueleto","shroomilin","sangue","ossos","sucata","mana","nulo","torre_vigia","hemodrenario","maquina_ima",
        "bola_fogo","veneno_mortal","congelante","choque_eletrico","dados_manipulados","refracao_temporal","eutanasia",
        "bloqueio_recurso","sangue_suga","espada_enferrujada","escudo_madeira","pocao_cura","grimorio_iniciante","pocao_mana",
        "armadilha_urso","loucura_mutua","raizes_espinhosas","destrocos","bencao_vida","maldicao_perda","bencao_decomposicao",
        "sangue_por_sangue","bau","frasco_sangue","vitamina_cerebro","elmo_ferro","frasco_acido","pantano_sombrio",
        "cemiterio","planicies_profanas","espada_quebrada"
    ];
}

function online_funcao_carta_por_id(_definition_id) {
    switch (_definition_id) {
        case "esquilo_gigante": return criar_dados_esquilo_evoluido;
        case "lobo_alfa": return criar_dados_lobo_evoluido;
        case "slime_digestao": return criar_dados_slime_digestao;
        case "carnica_ambulante": return criar_dados_carnica_ambulante;
    }
    var _indice = array_get_index(online_catalogo_ids(), _definition_id);
    var _catalogo = catalogo_cartas();
    return (_indice >= 0 && _indice < array_length(_catalogo)) ? _catalogo[_indice] : noone;
}

function online_tentar_jogar_carta_especial(_carta) {
    if (!instance_exists(_carta) || obj_controlador.modo_partida != "online") return false;
    var _categoria = _carta.categoria;
    if (_categoria != "magica" && _categoria != "item_equipavel" && _categoria != "item_consumivel"
        && _categoria != "armadilha" && _categoria != "terreno"
        && _categoria != "bencao" && _categoria != "maldicao") return false;

    var _payload = { cardId: _carta.online_instance_id };
    var _tipo_acao = "";
    var _valido = true;
    var _distancia_arrastada = point_distance(_carta.x, _carta.y, _carta.arrastar_inicio_x, _carta.arrastar_inicio_y);

    if (_categoria == "magica") {
        _tipo_acao = "play_spell";
        if (_carta.efeito_tipo == "bloqueio_recurso") {
            var _recurso_alvo = noone;
            var _menor = 65;
            for (var i = 0; i < instance_number(obj_recurso); i++) {
                var _recurso = instance_find(obj_recurso, i);
                var _dist = point_distance(_carta.x, _carta.y, _recurso.x, _recurso.y);
                if (_dist < _menor) { _menor = _dist; _recurso_alvo = _recurso; }
            }
            if (instance_exists(_recurso_alvo)) {
                _payload.resourceId = _recurso_alvo.online_instance_id;
                _payload.resourceType = _recurso_alvo.tipo;
                _payload.targetSeat = online_assento_do_lado(_recurso_alvo.dono);
            } else _valido = false;
        } else if (_carta.efeito_tipo == "dados_manipulados"
            || _carta.efeito_tipo == "refracao_temporal"
            || _carta.efeito_tipo == "buscar_sangue"
            || (array_length(_carta.efeitos_declarativos) > 0 && _carta.alvo_declarativo == "nenhum")) {
            _valido = _distancia_arrastada > 80;
        } else {
            var _alvo = noone;
            var _tipo_alvo = "tropa";
            var _menor = 65;
            for (var i = 0; i < instance_number(obj_carta); i++) {
                var _teste = instance_find(obj_carta, i);
                if (!_teste.travada || _teste.online_instance_id == "") continue;
                var _aceita;
                if (array_length(_carta.efeitos_declarativos) > 0) {
                    _aceita = (_carta.alvo_declarativo == "qualquer")
                        || (_carta.alvo_declarativo == "aliado" && _teste.dono == _carta.dono)
                        || (_carta.alvo_declarativo == "inimigo" && _teste.dono != _carta.dono);
                } else {
                    _aceita = (_carta.efeito_tipo == "eutanasia")
                        ? (_teste.vida <= 5) : (_teste.dono != _carta.dono);
                }
                var _dist = point_distance(_carta.x, _carta.y, _teste.x, _teste.y);
                if (_aceita && _dist < _menor) { _menor = _dist; _alvo = _teste; _tipo_alvo = "tropa"; }
            }
            if (_carta.efeito_tipo == "bola_fogo") {
                for (var i = 0; i < instance_number(obj_construcao); i++) {
                    var _teste_construcao = instance_find(obj_construcao, i);
                    if (_teste_construcao.dono == _carta.dono) continue;
                    var _dist = point_distance(_carta.x, _carta.y, _teste_construcao.x, _teste_construcao.y);
                    if (_dist < _menor) { _menor = _dist; _alvo = _teste_construcao; _tipo_alvo = "construcao"; }
                }
                var _pos_castelo = obter_posicao_castelo(lado_oposto(_carta.dono));
                var _dist_castelo = point_distance(_carta.x, _carta.y, _pos_castelo.x, _pos_castelo.y);
                if (_dist_castelo < 95 && _dist_castelo < _menor) {
                    _alvo = noone; _tipo_alvo = "castle"; _menor = _dist_castelo;
                }
            }
            if (instance_exists(_alvo)) {
                _payload.targetId = _alvo.online_instance_id;
                _payload.targetType = _tipo_alvo;
            } else if (_tipo_alvo == "castle" && _menor < 95) {
                _payload.targetType = "castle";
            } else _valido = false;
        }
    } else if (_categoria == "item_equipavel" || _categoria == "item_consumivel") {
        _tipo_acao = "play_item";
        var _precisa_alvo = (_categoria == "item_equipavel"
            || (array_length(_carta.efeitos_declarativos) > 0 && _carta.alvo_declarativo != "nenhum")
            || _carta.efeito_tipo == "aplicar_corrosao"
            || _carta.efeito_tipo == "aumentar_intelig"
            || _carta.cura_item > 0);
        if (_precisa_alvo) {
            var _alvo = noone;
            var _menor = 65;
            for (var i = 0; i < instance_number(obj_carta); i++) {
                var _teste = instance_find(obj_carta, i);
                if (!_teste.travada || _teste.online_instance_id == "") continue;
                if (array_length(_carta.efeitos_declarativos) > 0) {
                    var _aceita_item_online = (_carta.alvo_declarativo == "qualquer")
                        || (_carta.alvo_declarativo == "aliado" && _teste.dono == _carta.dono)
                        || (_carta.alvo_declarativo == "inimigo" && _teste.dono != _carta.dono);
                    if (!_aceita_item_online) continue;
                } else if (_carta.efeito_tipo != "aplicar_corrosao" && _teste.dono != _carta.dono) continue;
                var _dist = point_distance(_carta.x, _carta.y, _teste.x, _teste.y);
                if (_dist < _menor) { _menor = _dist; _alvo = _teste; }
            }
            if (instance_exists(_alvo)) _payload.targetId = _alvo.online_instance_id;
            else _valido = false;
        } else _valido = _distancia_arrastada > 80;
    } else if (_categoria == "armadilha") {
        _tipo_acao = "play_trap";
        var _slot = noone;
        var _menor = global.CARTA_LARGURA * 0.7;
        for (var i = 0; i < instance_number(obj_slot_batalha); i++) {
            var _teste_slot = instance_find(obj_slot_batalha, i);
            if (_carta.dono == "jogador" && _teste_slot.posicao < posicao_ataque()) continue;
            if (_carta.dono == "inimigo" && _teste_slot.posicao > posicao_ataque()) continue;
            var _dist = point_distance(_carta.x, _carta.y, _teste_slot.x, _teste_slot.y);
            if (_dist < _menor) { _menor = _dist; _slot = _teste_slot; }
        }
        if (instance_exists(_slot)) { _payload.lane = _slot.lane; _payload.position = _slot.posicao; }
        else _valido = false;
    } else {
        _tipo_acao = "play_effect";
        _valido = _distancia_arrastada > 80;
    }

    if (_valido && _carta.online_instance_id != "") {
        online_enviar_acao(_tipo_acao, _payload);
    } else {
        mostrar_aviso_regra("Solte a carta sobre um alvo válido", _carta.x, _carta.y);
    }
    iniciar_retorno_carta(_carta);
    _carta.esta_na_mao = true;
    return true;
}

function online_mensagem_erro(_motivo) {
    switch (_motivo) {
        case "limite_trocas_turno": return "Você já realizou 1 troca de item neste turno";
        case "partida_inativa": return "Aguardando o outro jogador comprar a mão";
        case "fora_do_turno": return "Aguarde o seu turno";
        case "revisao": return "A partida mudou; tente novamente";
        case "recursos_insuficientes": return "Recursos insuficientes";
        case "coluna_ocupada": return "Coluna ocupada: máximo de 1 tropa";
        case "base_ocupada": return "A casa da base está ocupada";
        case "casa_ocupada": return "A casa de destino está ocupada";
        case "construcao_ocupada": return "Já existe uma construção nessa coluna";
        case "limite_tropas_turno": return "Limite de tropas deste turno";
        case "limite_construcoes_turno": return "Limite de construções deste turno";
        case "recurso_ja_colocado": return "Você já colocou 1 recurso neste turno";
        case "recurso_bloqueado": return "Este recurso está bloqueado";
        case "recurso_invalido": return "Selecione uma carta de recurso válida";
        case "recurso_ja_retirado": return "Você já retirou 1 recurso neste turno";
        case "limite_recursos": return "Área de recursos cheia";
        case "movimento_fora_tabuleiro": return "Movimento inválido";
        case "alvo_invalido": return "Não há alvo válido";
        case "tropa_ja_moveu": return "Essa tropa já se moveu neste turno";
        case "tropa_recem_colocada": return "Esta tropa só pode avançar no seu próximo turno";
        case "tropa_ja_atacou": return "Essa tropa já atacou neste turno";
        case "avance_para_assalto": return "Avance até a posição de assalto primeiro";
        case "ataque_indisponivel": return "Essa tropa não possui esse tipo de ataque";
        case "limite_magias_turno": return "Limite de 2 magias por turno";
        case "primeiro_turno_bloqueado": return "Esta categoria ainda não pode ser usada no primeiro turno";
        case "limite_itens_turno": return "Limite de 3 itens por turno";
        case "limite_terreno_turno": return "Limite de 1 terreno por turno";
        case "mochila_cheia": return "A tropa não possui espaço para outro item";
        case "inteligencia_insuficiente": return "A tropa não tem inteligência suficiente";
        case "eutanasia_vida": return "Eutanásia exige uma tropa com até 5 de vida";
        case "recurso_nao_encontrado": return "Esse recurso não está mais no baralho";
        case "limite_efeitos_ativos": return "Não há espaço para outro efeito ativo";
        case "recurso_nao_gasto": return "Não há recurso gasto para revirar";
        case "armadilha_ocupada": return "Este espaço já possui uma armadilha";
        case "armadilha_nao_pronta": return "A armadilha ainda não foi ativada pelo gatilho";
        case "tropa_incapacitada": return "A condição da tropa impede esta ação";
        case "refracao_sem_carta": return "Jogue outra carta antes da Refração Temporal";
        case "habilidade_indisponivel": return "Esta tropa nao possui uma habilidade ativa";
        case "habilidade_ja_usada": return "A habilidade ja foi usada neste turno";
        case "habilidade_sem_alvo": return "A habilidade precisa de um inimigo a frente";
        case "sombra_recarregando": return "Sombra Translucida ainda esta recarregando";
        case "digestao_sem_usos": return "Digestao nao possui mais usos";
        case "digestao_alvo_invalido": return "Escolha uma tropa adjacente com menos de 4 de vida";
        case "carnica_preparada": return "Carnica Frenetica ja esta preparada";
        case "visao_ja_usada": return "Visao do Veu ja foi usada";
        case "hemodrenario_sem_sangue": return "Nao ha Sangue inimigo livre para drenar";
        case "hemodrenario_sem_recurso_gasto": return "Nao ha recurso proprio gasto para recuperar";
        case "arma_invalida": return "Essa arma nao esta equipada ou nao pode atacar";
        case "acao_item_ja_usada": return "Esta tropa ja mexeu em um item neste turno";
        case "tropa_sem_item": return "A tropa nao possui equipamento";
        case "transferencia_invalida": return "Escolha outra tropa aliada";
        case "grimorio_nao_equipado": return "O Grimorio nao esta equipado";
        case "grimorio_ja_usado": return "O Grimorio ja foi usado neste turno";
        case "habilidade_item_invalida": return "Opcao do equipamento invalida";
        case "defesa_fora_da_base": return "A tropa precisa estar na base para defender o castelo";
        case "evolucao_indisponivel": return "Essa tropa não possui evolução";
        case "evolucao_muito_cedo": return "A tropa precisa sobreviver 1 turno";
        case "limite_evolucoes_turno": return "Limite de 1 evolução por turno";
        case "escolha_critico_pendente": return "Escolha como resolver o acerto crítico";
        case "escolha_pendente": return "Conclua a escolha que está aberta";
        case "escolha_dado_manipulado_pendente": return "Escolha qual resultado do dado usar";
        case "escolha_ima_invalida": return "Escolha um equipamento da Máquina Imã";
        case "escolha_mitose_invalida": return "Escolha uma casa adjacente destacada";
    }
    return "A ação não foi aceita pelo servidor";
}


function online_mao_privada_contem(_instance_id) {
    for (var i = 0; i < array_length(global.online_mao_privada); i++) {
        if (global.online_mao_privada[i].instanceId == _instance_id) return true;
    }
    for (var t = 0; t < array_length(global.online_armadilhas_privadas); t++) {
        if (global.online_armadilhas_privadas[t].instanceId == _instance_id) return true;
    }
    return false;
}

function online_encontrar_carta_mao(_instance_id) {
    for (var i = 0; i < instance_number(obj_carta); i++) {
        var _carta = instance_find(obj_carta, i);
        if (_carta.esta_na_mao && _carta.online_instance_id == _instance_id) return _carta;
    }
    return noone;
}

function online_reconstruir_mao_privada() {
    if (!instance_exists(obj_controlador) || obj_controlador.modo_partida != "online") return;

    // Mantém as instâncias e a ordem organizada manualmente pelo jogador.
    var _nova_mao = [];
    for (var i = 0; i < array_length(obj_controlador.mao); i++) {
        var _existente = obj_controlador.mao[i];
        if (instance_exists(_existente)
            && _existente.esta_na_mao
            && _existente.online_instance_id != ""
            && online_mao_privada_contem(_existente.online_instance_id)) {
            array_push(_nova_mao, _existente);
        }
    }

    // Remove apenas cartas que realmente deixaram a mão (ou sobras locais sem ID).
    with (obj_carta) {
        if (esta_na_mao && (online_instance_id == "" || !online_mao_privada_contem(online_instance_id))) {
            instance_destroy();
        }
    }

    obj_controlador.ultima_carta_nao_tropa_jogador = online_funcao_carta_por_id(global.online_ultima_nao_tropa);
    var _mao_online = is_array(global.online_mao_privada) ? global.online_mao_privada : [];
    var _armadilhas_online = is_array(global.online_armadilhas_privadas) ? global.online_armadilhas_privadas : [];
    var _registros_visiveis = array_concat(_mao_online, _armadilhas_online);
    var _lado = online_lado_local();
    for (var r = 0; r < array_length(_registros_visiveis); r++) {
        var _registro = _registros_visiveis[r];
        var _carta = online_encontrar_carta_mao(_registro.instanceId);
        if (!instance_exists(_carta)) {
            var _funcao = online_funcao_carta_por_id(_registro.definitionId);
            if (_funcao == noone) continue;
            var _comprada = obj_controlador.mao_inicial_comprada;
            obj_controlador.mao_inicial_comprada = false;
            _carta = comprar_carta_do_deck_por_funcao(_funcao, obj_deck.x, obj_deck.y, _lado, false);
            obj_controlador.mao_inicial_comprada = _comprada;
            if (!instance_exists(_carta)) continue;
            _carta.online_instance_id = _registro.instanceId;
            _carta.dono = _lado;
            _carta.compra_atraso = r * 4;
        }
        if (variable_struct_exists(_registro, "lane")) {
            _carta.armadilha_lane = online_lane_local(_registro.lane);
            _carta.armadilha_posicao = online_posicao_local(_registro.position);
            _carta.armadilha_estado = _registro.ready ? "pronta" : "vigiando";
        }
        if (array_get_index(_nova_mao, _carta) < 0) array_push(_nova_mao, _carta);
    }
    obj_controlador.mao = _nova_mao;
    obj_controlador.mao_inicial_comprada = true;
    global.online_mao_pendente = false;
    organizar_mao();
}

function online_sprite_recurso(_tipo) {
    switch (_tipo) {
        case "sangue": return spr_recurso_sangue;
        case "ossos": return spr_recurso_ossos;
        case "sucata": return spr_recurso_sucata;
        case "mana": return spr_recurso_mana;
        case "nulo": return spr_recurso_nulo;
    }
    return spr_recurso_mana;
}

function online_criar_recurso_confirmado(_tipo, _dono, _virado, _quantidade = 1, _instance_id = "", _visual_anterior = noone, _atraso = 0, _bloqueio = 0) {
    var _slot = noone;
    for (var i = 0; i < instance_number(obj_slot_recurso); i++) {
        var _teste = instance_find(obj_slot_recurso, i);
        if (_teste.dono == _dono && !_teste.ocupado) { _slot = _teste; break; }
    }
    if (_slot == noone) return;
    var _recurso = instance_create_layer(_slot.x, _slot.y, "Instances", obj_recurso);
    _recurso.tipo = _tipo;
    _recurso.dono = _dono;
    _recurso.bloqueado_turnos = _bloqueio;
    _recurso.virado = _virado;
    _recurso.virado_anterior = _virado;
    _recurso.rotacao_atual = _virado ? 90 : 0;
    if (is_struct(_visual_anterior)) {
        _recurso.rotacao_atual = _visual_anterior.rotacao;
        _recurso.virado_anterior = _visual_anterior.estado_visual;
        _recurso.toque_virada_pendente = _visual_anterior.toque;
        _recurso.atraso_virada_visual = (_visual_anterior.virado != _virado)
            ? _atraso : _visual_anterior.atraso;
    }
    _recurso.quantidade = max(1, _quantidade);
    _recurso.online_instance_id = _instance_id;
    _recurso.sprite_index = online_sprite_recurso(_tipo);
    _recurso.escala_recurso = global.RECURSO_LARGURA / sprite_get_width(_recurso.sprite_index);
    _recurso.slot_atual = _slot;
    _recurso.destino_x = _slot.x;
    _recurso.destino_y = _slot.y;
    _slot.ocupado = true;
    _slot.recurso_atual = _recurso;
    if (_dono == "jogador") array_push(obj_controlador.recursos_jogador, _recurso);
    else array_push(obj_controlador.recursos_inimigo, _recurso);
}

function online_assinatura_recursos(_jogadores, _recursos = noone) {
    if (is_array(_recursos)) return json_stringify(_recursos);
    var _assinatura = "";
    var _tipos = ["mana", "sangue", "ossos", "sucata", "nulo"];
    for (var p = 0; p < array_length(_jogadores); p++) {
        var _dados = _jogadores[p];
        _assinatura += string(_dados.seat) + ":";
        for (var t = 0; t < array_length(_tipos); t++) {
            var _tipo = _tipos[t];
            if (!variable_struct_exists(_dados, _tipo)) continue;
            _assinatura += _tipo + "=" + string(variable_struct_get(_dados, _tipo))
                + "/" + string(variable_struct_get(_dados, _tipo + "Used")) + ";";
        }
    }
    return _assinatura;
}

function online_destino_pagamento(_acao) {
    var _d = _acao.payload;
    if (!is_struct(_d)) return noone;
    if (_acao.kind == "play_troop")
        return buscar_slot(online_lane_local(_d.lane), online_posicao_local(_d.position));
    if (_acao.kind == "play_construction")
        return online_slot_construcao(online_lado_do_assento(_acao.seat), online_lane_local(_d.lane));
    if (_acao.kind == "play_effect" && _d.category == "terreno") return instance_find(obj_slot_terreno, 0);
    if (_acao.kind == "play_trap") return noone;
    if (variable_struct_exists(_d, "targetId")) {
        var _alvo = online_encontrar_carta_campo(_d.targetId);
        if (_alvo != noone) return _alvo;
        return online_encontrar_construcao_campo(_d.targetId);
    }
    if (variable_struct_exists(_d, "cardId")) return online_encontrar_carta_campo(_d.cardId);
    return noone;
}

function online_reconstruir_recursos(_jogadores, _recursos = noone, _acao = noone) {
    var _assinatura = online_assinatura_recursos(_jogadores, _recursos);
    if (obj_controlador.online_recursos_assinatura == _assinatura) return;
    obj_controlador.online_recursos_assinatura = _assinatura;

    var _visuais_anteriores = {};
    if (is_array(_recursos)) with (obj_recurso) {
        if (online_instance_id != "") variable_struct_set(_visuais_anteriores, online_instance_id,
            { x: x, y: y, sprite_index: sprite_index, virado: virado, estado_visual: virado_anterior, rotacao: rotacao_atual,
              atraso: atraso_virada_visual, toque: toque_virada_pendente });
    }
    with (obj_recurso) instance_destroy();
    with (obj_slot_recurso) { ocupado = false; recurso_atual = noone; }
    obj_controlador.recursos_jogador = [];
    obj_controlador.recursos_inimigo = [];

    if (is_array(_recursos)) {
        var _indice_pagamento = 0;
        var _destino = is_struct(_acao) ? online_destino_pagamento(_acao) : noone;
        var _desvirou = false;
        for (var r = 0; r < array_length(_recursos); r++) {
            var _rr = _recursos[r];
            var _anterior = variable_struct_exists(_visuais_anteriores, _rr.instanceId)
                ? variable_struct_get(_visuais_anteriores, _rr.instanceId) : noone;
            var _atraso = 0;
            if (is_struct(_anterior) && _anterior.virado != _rr.used) {
                if (_rr.used) {
                    _atraso = min(15, _indice_pagamento * 3);
                    if (is_struct(_acao) && _acao.seat == _rr.owner)
                        registrar_rastro_pagamento(_anterior, _destino, _indice_pagamento);
                    _indice_pagamento++;
                } else _desvirou = true;
            }
            online_criar_recurso_confirmado(_rr.type, online_lado_do_assento(_rr.owner),
                _rr.used, _rr.amount, _rr.instanceId, _anterior, _atraso,
                variable_struct_exists(_rr, "blockedTurns") ? _rr.blockedTurns : 0);
        }
        if (_desvirou) audio_play_sound(snd_shuffle, 1, false, 0.15, 0, 1.18);
        return;
    }

    var _tipos = ["mana", "sangue", "ossos", "sucata", "nulo"];
    for (var p = 0; p < array_length(_jogadores); p++) {
        var _dados = _jogadores[p];
        var _dono = online_lado_do_assento(_dados.seat);
        for (var t = 0; t < array_length(_tipos); t++) {
            var _tipo = _tipos[t];
            if (!variable_struct_exists(_dados, _tipo)) continue;
            var _total = variable_struct_get(_dados, _tipo);
            var _gastos = variable_struct_get(_dados, _tipo + "Used");
            for (var n = 0; n < _total; n++) online_criar_recurso_confirmado(_tipo, _dono, n < _gastos);
        }
    }
}

function online_encontrar_construcao_campo(_instance_id) {
    for (var i = 0; i < instance_number(obj_construcao); i++) {
        var _construcao = instance_find(obj_construcao, i);
        if (variable_instance_exists(_construcao, "online_instance_id")
            && _construcao.online_instance_id == _instance_id) return _construcao;
    }
    return noone;
}

function online_slot_construcao(_dono, _lane) {
    for (var i = 0; i < instance_number(obj_slot_construcao); i++) {
        var _slot = instance_find(obj_slot_construcao, i);
        if (_slot.dono == _dono && _slot.lane == _lane) return _slot;
    }
    return noone;
}

function online_criar_carta_publica(_registro, _animar_mitose = false) {
    var _funcao = online_funcao_carta_por_id(_registro.definitionId);
    if (_funcao == noone) return noone;
    var _dados = _funcao();
    var _dono = online_lado_do_assento(_registro.owner);

    if (_registro.category == "tropa") {
        var _slot = buscar_slot(online_lane_local(_registro.lane), online_posicao_local(_registro.position));
        if (_slot == noone) return noone;
        var _comprada = obj_controlador.mao_inicial_comprada;
        obj_controlador.mao_inicial_comprada = false;
        var _carta = comprar_carta_do_deck_por_funcao(_funcao, _slot.x, _slot.y, _dono, false);
        obj_controlador.mao_inicial_comprada = _comprada;
        _carta.online_instance_id = _registro.instanceId;
        _carta.online_presente = true;
        _carta.esta_na_mao = false;
        _carta.compra_animando = false;
        _carta.travada = true;
        _carta.depth = -100; // Camada das tropas no campo, atrás dos dados de combate.
        _carta.dono = _dono;
        _carta.lane_atual = online_lane_local(_registro.lane);
        _carta.posicao_atual = online_posicao_local(_registro.position);
        _carta.vida = _registro.life;
        _carta.vida_maxima = _registro.maxLife;
        _carta.moveu_este_turno = _registro.moved;
        _carta.turnos_no_campo = _registro.moved ? 0 : 1;
        _carta.atacou_este_turno = _registro.attacked;
        _carta.defendendo_castelo = variable_struct_exists(_registro, "defendingCastle") && _registro.defendingCastle;
        online_sincronizar_condicoes(_carta, _registro);
        _carta.slot_atual = _slot;
        _carta.x = _slot.x; _carta.y = _slot.y;
        _slot.ocupado = true; _slot.carta_atual = _carta;
        if (variable_struct_exists(_registro, "mitosisRevision")) {
            _carta.destino_x = _slot.x;
            _carta.destino_y = _slot.y;
            _carta.mitose_pouso = _animar_mitose ? 1 : 0;
            return _carta;
        }
        var _destino_entrada_x = _slot.x; var _destino_entrada_y = _slot.y;
        _carta.x = room_width / 2;
        _carta.y = (_dono == "jogador") ? room_height + 45 : -45;
        iniciar_pulo_tropa(_carta, _destino_entrada_x, _destino_entrada_y, true);
        return _carta;
    }

    if (_registro.category == "construcao") {
        var _slot_construcao = online_slot_construcao(_dono, online_lane_local(_registro.lane));
        if (_slot_construcao == noone) return noone;
        var _construcao = instance_create_layer(_slot_construcao.x, _slot_construcao.y, "Instances", obj_construcao);
        _construcao.entrada_visual_timer = 42;
        _construcao.entrada_visual_duracao = 42;
        _construcao.online_instance_id = _registro.instanceId;
        _construcao.online_presente = true;
        _construcao.nome_construcao = _dados.nome;
        _construcao.nome_carta = _dados.nome;
        _construcao.custo = _dados.custo;
        _construcao.dono = _dono;
        _construcao.lane_atual = online_lane_local(_registro.lane);
        _construcao.vida = _registro.life;
        _construcao.vida_maxima = _registro.maxLife;
        _construcao.slot_atual = _slot_construcao;
        _construcao.efeito_construcao = variable_struct_exists(_dados, "efeito_construcao") ? _dados.efeito_construcao : "";
        _construcao.dado_efeito = variable_struct_exists(_dados, "dado_efeito") ? _dados.dado_efeito : 0;
        _construcao.tem_habilidade_construcao = (_construcao.efeito_construcao != "");
        if (_dados.sprite_carta != noone) {
            _construcao.sprite_index = _dados.sprite_carta;
            _construcao.usa_sprite_carta = true;
            _construcao.tem_arte_propria = true;
            _construcao.escala_visual_base = min((global.CARTA_LARGURA * 0.60) / sprite_get_width(_dados.sprite_carta), (global.CARTA_ALTURA * 0.60) / sprite_get_height(_dados.sprite_carta));
            _construcao.image_xscale = _construcao.escala_visual_base;
            _construcao.image_yscale = _construcao.escala_visual_base;
            _construcao.vida_pos_x = clamp((variable_struct_exists(_dados, "vida_pos_x") ? _dados.vida_pos_x : 0.11) + 0.05, 0, 1);
            _construcao.vida_pos_y = clamp((variable_struct_exists(_dados, "vida_pos_y") ? _dados.vida_pos_y : 0.07) + 0.05, 0, 1);
        }
        _slot_construcao.ocupado = true;
        _slot_construcao.construcao_atual = _construcao;
        tocar_som_variado("encaixe", 0.55, random_range(0.85, 1.15));
        return _construcao;
    }
    return noone;
}

function online_sincronizar_equipamentos(_carta, _ids) {
    if (!is_array(_ids)) _ids = [];
    var _assinatura = "";
    for (var i = 0; i < array_length(_ids); i++) _assinatura += string(_ids[i]) + ";";
    if (variable_instance_exists(_carta, "online_equipamentos_assinatura")
        && _carta.online_equipamentos_assinatura == _assinatura) return;
    _carta.online_equipamentos_assinatura = _assinatura;
    _carta.itens_equipados = [];
    for (var i = 0; i < array_length(_ids); i++) {
        var _funcao = online_funcao_carta_por_id(_ids[i]);
        if (_funcao == noone) continue;
        var _dados = _funcao();
        var _item_online = criar_dados_item_equipado(
            _dados.nome,
            variable_struct_exists(_dados, "sprite_carta") ? _dados.sprite_carta : noone,
            _funcao,
            variable_struct_exists(_dados, "bonus_mod_dano") ? _dados.bonus_mod_dano : 0,
            variable_struct_exists(_dados, "bonus_defesa") ? _dados.bonus_defesa : 0,
            variable_struct_exists(_dados, "sobrescreve_dado_dano") ? _dados.sobrescreve_dado_dano : 0,
            variable_struct_exists(_dados, "sobrescreve_mod_dano") ? _dados.sobrescreve_mod_dano : 0,
            variable_struct_exists(_dados, "efeito_item") ? _dados.efeito_item : "",
            variable_struct_exists(_dados, "sinergias") ? _dados.sinergias : []
        );
        _item_online.online_definition_id = _ids[i];
        array_push(_carta.itens_equipados, _item_online);
    }
    recalcular_itens_tropa(_carta);
}

function online_sincronizar_efeitos_ativos(_jogadores, _terreno_id) {
    obj_controlador.bencaos_jogador = [];
    obj_controlador.bencaos_inimigo = [];
    obj_controlador.maldicoes_jogador = [];
    obj_controlador.maldicoes_inimigo = [];
    obj_controlador.dados_manipulados_valor_jogador = 0;
    obj_controlador.dados_manipulados_usos_jogador = 0;
    obj_controlador.dados_manipulados_valor_inimigo = 0;
    obj_controlador.dados_manipulados_usos_inimigo = 0;
    for (var p = 0; p < array_length(_jogadores); p++) {
        var _dados = _jogadores[p];
        var _dono = online_lado_do_assento(_dados.seat);
        var _efeitos = variable_struct_exists(_dados, "activeEffects") ? _dados.activeEffects : [];
        for (var e = 0; e < array_length(_efeitos); e++) {
            var _registro_efeito = _efeitos[e];
            var _efeito = is_struct(_registro_efeito) && variable_struct_exists(_registro_efeito, "effect")
                ? _registro_efeito.effect : _registro_efeito;
            if (is_string(_efeito) && string_pos("dados_manipulados:", _efeito) == 1) {
                var _partes_dado = string_split(_efeito, ":");
                if (array_length(_partes_dado) >= 3) {
                    if (_dono == "jogador") {
                        obj_controlador.dados_manipulados_valor_jogador = real(_partes_dado[1]);
                        obj_controlador.dados_manipulados_usos_jogador = real(_partes_dado[2]);
                    } else {
                        obj_controlador.dados_manipulados_valor_inimigo = real(_partes_dado[1]);
                        obj_controlador.dados_manipulados_usos_inimigo = real(_partes_dado[2]);
                    }
                }
                continue;
            }

            var _categoria_efeito = is_struct(_registro_efeito)
                && variable_struct_exists(_registro_efeito, "category")
                ? _registro_efeito.category
                : ((_efeito == "perde_vida_ao_morrer") ? "maldicao" : "bencao");
            var _nome_efeito = is_struct(_registro_efeito)
                && variable_struct_exists(_registro_efeito, "name")
                ? _registro_efeito.name
                : ((_categoria_efeito == "maldicao") ? "Maldição ativa" : "Bênção ativa");
            var _sprite_efeito = noone;
            if (is_struct(_registro_efeito) && variable_struct_exists(_registro_efeito, "definitionId")) {
                var _funcao_efeito = online_funcao_carta_por_id(_registro_efeito.definitionId);
                if (_funcao_efeito != noone) {
                    var _dados_efeito = _funcao_efeito();
                    if (variable_struct_exists(_dados_efeito, "sprite_carta"))
                        _sprite_efeito = _dados_efeito.sprite_carta;
                }
            }
            if (_categoria_efeito == "maldicao")
                adicionar_maldicao(_dono, _efeito, _nome_efeito, _sprite_efeito);
            else
                adicionar_bencao(_dono, _efeito, _nome_efeito, _sprite_efeito);
        }
        if (variable_struct_exists(_dados, "blockedResource")) {
            with (obj_recurso) {
                if (dono == _dono) bloqueado_turnos = (tipo == _dados.blockedResource) ? _dados.blockedTurns : 0;
            }
        }
    }
    obj_controlador.terreno_ativo = "";
    obj_controlador.terreno_bonus_defesa = 0;
    if (_terreno_id != "") {
        var _funcao_terreno = online_funcao_carta_por_id(_terreno_id);
        if (_funcao_terreno != noone) {
            var _dados_terreno = _funcao_terreno();
            obj_controlador.terreno_bonus_defesa = variable_struct_exists(_dados_terreno, "bonus_defesa_global") ? _dados_terreno.bonus_defesa_global : 0;
            obj_controlador.terreno_ativo = variable_struct_exists(_dados_terreno, "efeito_terreno")
                ? _dados_terreno.efeito_terreno : "";
        }
    }
    online_sincronizar_terreno_visual(_terreno_id);
}

function online_atualizar_carta_publica(_registro, _animar_mitose = false) {
    var _instancia = (_registro.category == "construcao")
        ? online_encontrar_construcao_campo(_registro.instanceId)
        : online_encontrar_carta_campo(_registro.instanceId);
    if (!instance_exists(_instancia)) return online_criar_carta_publica(_registro, _animar_mitose);

    if (_registro.category == "tropa" && _instancia.nome_carta != _registro.name) {
        // Cria a evolução primeiro. Se o cliente ainda não conhecer uma evolução futura,
        // mantém a forma atual no campo em vez de fazê-la desaparecer.
        var _nova_evo = online_criar_carta_publica(_registro);
        if (!instance_exists(_nova_evo)) {
            _instancia.online_presente = true;
            return _instancia;
        }
        _nova_evo.evolucao_sprite_anterior = _instancia.sprite_index;
        _instancia.slot_atual = noone;
        _instancia.online_instance_id = "";
        instance_destroy(_instancia);
        _nova_evo = online_atualizar_carta_publica(_registro);
        if (instance_exists(_nova_evo)) {
            _nova_evo.evoluindo = true;
            _nova_evo.evolucao_progresso = 0;
            mostrar_feedback("EVOLUIU!", _nova_evo.x, _nova_evo.y - 45, c_lime, 55);
        }
        return _nova_evo;
    }

    _instancia.online_presente = true;
    _instancia.vida = _registro.life;
    _instancia.vida_maxima = _registro.maxLife;
    _instancia.dono = online_lado_do_assento(_registro.owner);
    _instancia.lane_atual = online_lane_local(_registro.lane);

    if (_registro.category == "tropa") {
        var _slot = buscar_slot(online_lane_local(_registro.lane), online_posicao_local(_registro.position));
        if (_slot != noone && _instancia.slot_atual != _slot) {
            if (_instancia.slot_atual != noone) {
                _instancia.slot_atual.ocupado = false;
                _instancia.slot_atual.carta_atual = noone;
            }
            _instancia.slot_atual = _slot;
            _slot.ocupado = true;
            _slot.carta_atual = _instancia;
            iniciar_pulo_tropa(_instancia, _slot.x, _slot.y);
        }
        _instancia.posicao_atual = online_posicao_local(_registro.position);
        _instancia.moveu_este_turno = _registro.moved;
        if (!_registro.moved) _instancia.turnos_no_campo = max(1, _instancia.turnos_no_campo);
        _instancia.atacou_este_turno = _registro.attacked;
        _instancia.defendendo_castelo = variable_struct_exists(_registro, "defendingCastle") && _registro.defendingCastle;
        if (variable_struct_exists(_registro, "turnsInPlay")) _instancia.turnos_no_campo = _registro.turnsInPlay;
        if (variable_struct_exists(_registro, "abilityState") && is_struct(_registro.abilityState)) {
            var _habilidade_estado = _registro.abilityState;
            _instancia.habilidade_usada_este_turno = variable_struct_exists(_habilidade_estado, "used") && _habilidade_estado.used;
            _instancia.sombra_ativa = variable_struct_exists(_habilidade_estado, "shadowTurns") && _habilidade_estado.shadowTurns > 0;
            _instancia.sombra_cooldown = variable_struct_exists(_habilidade_estado, "shadowCooldown") ? _habilidade_estado.shadowCooldown : 0;
            _instancia.iludido_por_imitacao = variable_struct_exists(_habilidade_estado, "illusion") && _habilidade_estado.illusion;
            _instancia.testado_olhar_vazio = variable_struct_exists(_habilidade_estado, "gazeTested") && _habilidade_estado.gazeTested;
            _instancia.visao_do_veu_usada = variable_struct_exists(_habilidade_estado, "veilUsed") && _habilidade_estado.veilUsed;
            _instancia.imune_armadilha_usos = variable_struct_exists(_habilidade_estado, "trapImmunity") ? _habilidade_estado.trapImmunity : 0;
            _instancia.imune_armadilha = _instancia.imune_armadilha_usos > 0;
            _instancia.digestao_usos = variable_struct_exists(_habilidade_estado, "digestionUses") ? _habilidade_estado.digestionUses : 0;
            _instancia.digestao_cadaver_disponivel = variable_struct_exists(_habilidade_estado, "corpseAvailable") && _habilidade_estado.corpseAvailable;
            _instancia.carnica_estado_proximo_ataque = variable_struct_exists(_habilidade_estado, "frenzy")
                ? ((_habilidade_estado.frenzy == "self") ? "autoataque" : _habilidade_estado.frenzy) : "";
            _instancia.troca_item_usada_este_turno = variable_struct_exists(_habilidade_estado, "itemActionUsed")
                && _habilidade_estado.itemActionUsed;
            _instancia.grimorio_usado_este_turno = variable_struct_exists(_habilidade_estado, "grimoireUsed")
                && _habilidade_estado.grimoireUsed;
            _instancia.grimorio_escudo_ativo = variable_struct_exists(_habilidade_estado, "grimoireShield")
                && _habilidade_estado.grimoireShield;
            var _defesa_magica_base_online = variable_instance_exists(_instancia, "defesa_magica_base")
                ? _instancia.defesa_magica_base : _instancia.defesa_magica;
            _instancia.defesa_magica_base = _defesa_magica_base_online;
            _instancia.defesa_magica = _defesa_magica_base_online + (_instancia.grimorio_escudo_ativo ? 2 : 0);
        }
        online_sincronizar_condicoes(_instancia, _registro);
        if (variable_struct_exists(_registro, "intelligence")) _instancia.nivel_inteligencia = _registro.intelligence;
        online_sincronizar_equipamentos(_instancia, variable_struct_exists(_registro, "equipment") ? _registro.equipment : []);
    } else {
        var _slot_construcao = online_slot_construcao(_instancia.dono, online_lane_local(_registro.lane));
        if (_slot_construcao != noone && _instancia.slot_atual != _slot_construcao) {
            if (_instancia.slot_atual != noone) {
                _instancia.slot_atual.ocupado = false;
                _instancia.slot_atual.construcao_atual = noone;
            }
            _instancia.slot_atual = _slot_construcao;
            _instancia.x = _slot_construcao.x;
            _instancia.y = _slot_construcao.y;
            _slot_construcao.ocupado = true;
            _slot_construcao.construcao_atual = _instancia;
        }
        if (variable_struct_exists(_registro, "abilityState") && is_struct(_registro.abilityState))
            _instancia.habilidade_usada_este_turno = variable_struct_exists(_registro.abilityState, "used") && _registro.abilityState.used;
    }
    return _instancia;
}

function online_remover_cartas_ausentes() {
    with (obj_carta) {
        if (travada && online_instance_id != "" && !online_presente) {
            if (slot_atual != noone && slot_atual.carta_atual == id) {
                slot_atual.ocupado = false;
                slot_atual.carta_atual = noone;
            }
            instance_destroy();
        }
    }
    with (obj_construcao) {
        if (variable_instance_exists(id, "online_instance_id")
            && online_instance_id != ""
            && !online_presente) {
            if (slot_atual != noone) {
                slot_atual.ocupado = false;
                slot_atual.construcao_atual = noone;
            }
            instance_destroy();
        }
    }
}

function online_encontrar_visual_armadilha(_instance_id) {
    for (var i = 0; i < instance_number(obj_terreno_ativo); i++) {
        var _visual = instance_find(obj_terreno_ativo, i);
        if (variable_instance_exists(_visual, "online_trap_id") && _visual.online_trap_id == _instance_id) return _visual;
    }
    return noone;
}

function online_sincronizar_armadilhas_publicas(_armadilhas) {
    if (!is_array(_armadilhas)) _armadilhas = [];
    with (obj_terreno_ativo) {
        if (variable_instance_exists(id, "online_trap_id") && online_trap_id != "") online_presente = false;
    }
    for (var i = 0; i < array_length(_armadilhas); i++) {
        var _registro = _armadilhas[i];
        var _slot = buscar_slot(online_lane_local(_registro.lane), online_posicao_local(_registro.position));
        if (_registro.definitionId != "") {
            var _botao = online_encontrar_carta_mao(_registro.instanceId);
            if (instance_exists(_botao)) {
                _botao.armadilha_lane = online_lane_local(_registro.lane);
                _botao.armadilha_posicao = online_posicao_local(_registro.position);
                _botao.armadilha_estado = _registro.ready ? "pronta" : "vigiando";
            }
        }
        if (_slot == noone) continue;
        var _visual = online_encontrar_visual_armadilha(_registro.instanceId);
        if (!instance_exists(_visual)) {
            _visual = instance_create_layer(_slot.x, _slot.y, "Instances", obj_terreno_ativo);
            _visual.online_trap_id = _registro.instanceId;
            _visual.entrando = false;
            _visual.image_angle = 0;
            _visual.depth = 50;
            _visual.alpha_visual = 0.48;
        }
        _visual.online_presente = true;
        _visual.x = _slot.x;
        _visual.y = _slot.y;
        var _sprite = spr_deck;
        if (_registro.definitionId != "") {
            var _funcao = online_funcao_carta_por_id(_registro.definitionId);
            if (_funcao != noone) {
                var _dados = _funcao();
                if (variable_struct_exists(_dados, "sprite_carta") && _dados.sprite_carta != noone) _sprite = _dados.sprite_carta;
            }
        }
        _visual.sprite_index = _sprite;
        _visual.escala_base = (global.CARTA_LARGURA * 0.60) / sprite_get_width(_sprite);
    }
    with (obj_terreno_ativo) {
        if (variable_instance_exists(id, "online_trap_id") && online_trap_id != "" && !online_presente) instance_destroy();
    }
}

function online_aplicar_estado_publico(_estado) {
    if (!instance_exists(obj_controlador) || obj_controlador.modo_partida != "online") return;
    if (_estado.revision < obj_controlador.online_estado_aplicado_revisao) return;

    var _revisao_anterior = obj_controlador.online_estado_aplicado_revisao;
    var _acompanhando = _revisao_anterior >= 0 && !variable_struct_exists(_estado, "ressincronizado");
    var _turno_visual_anterior = obj_controlador.turno;
    // Só ligamos gastos a uma ação quando vimos exatamente essa transição.
    var _acao = obj_controlador.online_acao_pagamento;
    if (!is_struct(_acao) || _acao.revision != _estado.revision
        || _estado.revision != obj_controlador.online_estado_aplicado_revisao + 1) _acao = noone;
    obj_controlador.online_vencedor = _estado.phase == "finished" && _estado.winner >= 0
        ? online_lado_do_assento(_estado.winner) : "";
    obj_controlador.online_fim_saida = obj_controlador.online_vencedor != ""
        && variable_struct_exists(_estado, "lastAction") && (_estado.lastAction == "concede" || _estado.lastAction == "disconnect");
    obj_controlador.online_oponente_saiu = array_length(_estado.players) < 2;
    obj_controlador.turnos_completos = max(0, (_estado.turnNumber - 1) div 2);
    if (_estado.phase == "finished" && variable_struct_exists(_estado, "finalBlow") && is_struct(_estado.finalBlow)) {
        obj_controlador.golpe_final_origem = _estado.finalBlow.source;
        obj_controlador.golpe_final_vida = _estado.finalBlow.lifeLost;
    } else {
        obj_controlador.golpe_final_origem = "";
        obj_controlador.golpe_final_vida = 0;
    }
    global.online_fase = _estado.phase;
    global.online_revisao = max(global.online_revisao, _estado.revision);
    obj_controlador.online_estado_aplicado_revisao = _estado.revision;
    obj_controlador.turno = online_lado_do_assento(_estado.currentPlayer);
    obj_controlador.partida_iniciada = (_estado.phase == "playing");
    if (obj_controlador.online_vencedor != "") obj_controlador.disputa_inicial_estado = "concluida";
    if (obj_controlador.partida_iniciada) obj_controlador.disputa_inicial_estado = "concluida";
    if (_estado.phase == "drawing") {
        var _mao_inicial_comprada = false;
        for (var _pd = 0; _pd < array_length(_estado.players); _pd++) {
            if (_estado.players[_pd].seat == global.online_assento
                && variable_struct_exists(_estado.players[_pd], "initialHandDrawn"))
                _mao_inicial_comprada = _estado.players[_pd].initialHandDrawn;
        }
        obj_controlador.disputa_inicial_estado = _mao_inicial_comprada ? "online_aguardando_mao" : "aguardando_deck";
    }
    if (_estado.phase == "initiative" || _estado.phase == "choose_first") {
        obj_controlador.disputa_inicial_estado = "online_iniciativa";
        global.online_vencedor_iniciativa = _estado.initiativeWinner;
        for (var _pi = 0; _pi < array_length(_estado.players); _pi++) {
            var _valor_ini = _estado.players[_pi].initiative;
            global.online_iniciativa[_estado.players[_pi].seat] = (_valor_ini > 0) ? _valor_ini : -1;
        }
    }
    obj_controlador.online_aguardando_turno = false;
    online_atualizar_nomes(_estado.players);
    if (variable_struct_exists(_estado, "cemetery") && is_array(_estado.cemetery)
        && array_length(_estado.cemetery) >= 2) {
        obj_controlador.cemiterio_jogador = _estado.cemetery[global.online_assento];
        obj_controlador.cemiterio_inimigo = _estado.cemetery[1 - global.online_assento];
    }
    if (variable_struct_exists(_estado, "abyss") && is_array(_estado.abyss)
        && array_length(_estado.abyss) >= 2) {
        obj_controlador.abismo_jogador = _estado.abyss[global.online_assento];
        obj_controlador.abismo_inimigo = _estado.abyss[1 - global.online_assento];
    }
    for (var p = 0; p < array_length(_estado.players); p++) {
        var _jogador = _estado.players[p];
        var _lado_jogador_online = online_lado_do_assento(_jogador.seat);
        variable_struct_set(obj_controlador.resumos_turno_online, _lado_jogador_online,
            variable_struct_exists(_jogador, "turnUsage") ? _jogador.turnUsage : noone);
        variable_struct_set(obj_controlador.troca_item_usada_por_lado, _lado_jogador_online,
            variable_struct_exists(_jogador, "itemSwapUsed") && _jogador.itemSwapUsed);
        if (_acompanhando && is_struct(_acao) && _acao.kind != "concede" && _acao.kind != "disconnect") {
            var _anterior = _lado_jogador_online == "jogador" ? obj_controlador.vida_jogador : obj_controlador.vida_inimigo;
            registrar_impacto_mesa(_anterior, _jogador.life);
        }
        if (_lado_jogador_online == "jogador") { obj_controlador.vida_jogador = _jogador.life; obj_controlador.primeiro_turno_jogador = !_jogador.hasTakenTurn; }
        else { obj_controlador.vida_inimigo = _jogador.life; obj_controlador.primeiro_turno_inimigo = !_jogador.hasTakenTurn; }
    }

    online_reconstruir_recursos(_estado.players,
        variable_struct_exists(_estado, "resources") ? _estado.resources : noone, _acao);
    online_sincronizar_efeitos_ativos(_estado.players, _estado.terrainDefinitionId);
    obj_controlador.nevoa_dono=(variable_struct_exists(_estado,"fogProtectedSeat")
        && _estado.fogProtectedSeat>=0 && _estado.terrainDefinitionId=="cemiterio")
        ? online_lado_do_assento(_estado.fogProtectedSeat) : "";
    with (obj_carta) {
        if (travada && online_instance_id != "") online_presente = false;
    }
    with (obj_construcao) {
        if (variable_instance_exists(id, "online_instance_id") && online_instance_id != "") online_presente = false;
    }
    for (var c = 0; c < array_length(_estado.cards); c++) {
        var _registro = _estado.cards[c];
        var _nasceu_agora = _acompanhando && variable_struct_exists(_registro, "mitosisRevision")
            && _registro.mitosisRevision > _revisao_anterior && _registro.mitosisRevision <= _estado.revision;
        online_atualizar_carta_publica(_registro, _nasceu_agora);
    }
    online_remover_cartas_ausentes();
    online_sincronizar_armadilhas_publicas(variable_struct_exists(_estado, "traps") ? _estado.traps : []);
    organizar_mao();
    if (_estado.phase == "playing" && _turno_visual_anterior != obj_controlador.turno)
        anunciar_turno(obj_controlador.turno);
}


function online_encontrar_carta_campo(_instance_id) {
    for (var i = 0; i < instance_number(obj_carta); i++) {
        var _carta = instance_find(obj_carta, i);
        if (_carta.travada && _carta.online_instance_id == _instance_id) return _carta;
    }
    return noone;
}

function online_animar_confirmacao(_mensagem) {
    if (!instance_exists(obj_controlador) || !is_struct(_mensagem) || !is_struct(_mensagem.payload)) return;
    registrar_historico_online(_mensagem);
    var _dados = _mensagem.payload;
    if (variable_struct_exists(_dados, "passiveEvents") && is_array(_dados.passiveEvents)) {
        for (var _pe = 0; _pe < array_length(_dados.passiveEvents); _pe++) {
            var _evento_passivo = _dados.passiveEvents[_pe];
            var _lado_passivo = online_lado_do_assento(_evento_passivo.seat);
            var _valor_passivo = max(0, _evento_passivo.amount);
            var _y_passivo = (_lado_passivo == "jogador") ? room_height - 92 : 92;
            if (_evento_passivo.kind == "curse_damage") {
                causar_dano_castelo(_lado_passivo, _valor_passivo);
                audio_play_sound(snd_maldicao, 2, false, 0.72, 0, random_range(0.90, 1.04));
                mostrar_feedback("MALDIÇÃO: -" + string(_valor_passivo) + " VIDA", room_width / 2, _y_passivo, c_purple, 88);
            } else if (_evento_passivo.kind == "blessing_heal") {
                if (_lado_passivo == "jogador") obj_controlador.vida_jogador = min(20, obj_controlador.vida_jogador + _valor_passivo);
                else obj_controlador.vida_inimigo = min(20, obj_controlador.vida_inimigo + _valor_passivo);
                audio_play_sound(snd_bencao, 2, false, 0.65, 0, random_range(0.94, 1.08));
                mostrar_feedback("BÊNÇÃO: +" + string(_valor_passivo) + " VIDA", room_width / 2, _y_passivo, c_lime, 88);
            }
        }
    }
    if (_mensagem.kind == "place_resource") {
        tocar_som_variado("recurso", 0.30);
        mostrar_feedback("RECURSO COLOCADO", room_width / 2, (_mensagem.seat == global.online_assento) ? room_height - 155 : 120, c_aqua, 48);
        return;
    }
    if (_mensagem.kind == "play_troop" || _mensagem.kind == "play_construction" || _mensagem.kind == "evolve_troop") {
        var _id_entrada_campo = "";
        if (variable_struct_exists(_dados, "instanceId")) {
            _id_entrada_campo = _dados.instanceId;
        } else if (variable_struct_exists(_dados, "cardId")) {
            _id_entrada_campo = _dados.cardId;
        }

        var _entrada_campo = noone;
        if (_id_entrada_campo != "") {
            _entrada_campo = (_mensagem.kind == "play_construction")
                ? online_encontrar_construcao_campo(_id_entrada_campo)
                : online_encontrar_carta_campo(_id_entrada_campo);
        }
        if (instance_exists(_entrada_campo)) mostrar_feedback(_mensagem.kind == "evolve_troop" ? "EVOLUIU!" : "CARTA COLOCADA", _entrada_campo.x, _entrada_campo.y - 46, c_lime, 52);
        return;
    }
    if (_mensagem.kind == "choose_mitosis") {
        var _filho_mitose = online_encontrar_carta_campo(_dados.instanceId);
        if (instance_exists(_filho_mitose)) {
            mostrar_feedback("MITOSE!", _filho_mitose.x, _filho_mitose.y - 48, c_lime, 72);
            tocar_som_variado("encaixe", 0.52, random_range(0.92, 1.08));
        }
        return;
    }
    if (_mensagem.kind == "choose_magnet") {
        var _origem_ima = online_encontrar_construcao_campo(_dados.sourceCardId);
        if (!instance_exists(_origem_ima)) _origem_ima = online_encontrar_carta_campo(_dados.sourceCardId);
        var _funcao_item_ima = online_funcao_carta_por_id(_dados.itemDefinitionId);
        if (instance_exists(_origem_ima) && _funcao_item_ima != noone) {
            var _dados_item_ima = _funcao_item_ima();
            var _sprite_item_ima = variable_struct_exists(_dados_item_ima, "sprite_carta")
                ? _dados_item_ima.sprite_carta : noone;
            criar_animacao_item(_sprite_item_ima, _origem_ima.x, _origem_ima.y, room_width / 2,
                (_mensagem.seat == global.online_assento) ? room_height - 70 : 70, c_aqua);
            mostrar_feedback("EQUIPAMENTO RECUPERADO", _origem_ima.x, _origem_ima.y - 44, c_aqua, 75);
        }
        return;
    }

    if (_mensagem.kind == "set_castle_defense") {
        var _defensor_online = online_encontrar_carta_campo(_dados.cardId);
        if (instance_exists(_defensor_online)) mostrar_feedback(_dados.defending ? "DEFENDENDO" : "DEFESA REMOVIDA", _defensor_online.x, _defensor_online.y - 42, c_aqua, 48);
        return;
    }
    if (_mensagem.kind == "use_ability") {
        var _origem_habilidade = online_encontrar_carta_campo(_dados.cardId);
        if (variable_struct_exists(_dados,"targetId") && _dados.ability != "imitacao")
            ligar_efeito_alvo(_origem_habilidade,online_encontrar_carta_campo(_dados.targetId),c_aqua);
        if (variable_struct_exists(_dados, "ability") && _dados.ability == "imitacao"
            && variable_struct_exists(_dados, "attackerRoll") && variable_struct_exists(_dados, "defenderRoll")) {
            apresentar_teste_imitacao(_origem_habilidade, online_encontrar_carta_campo(_dados.targetId),
                _dados.attackerRoll, _dados.defenderRoll);
        }
        if (variable_struct_exists(_dados, "attacks") && is_array(_dados.attacks)) {
            for (var _ga = 0; _ga < array_length(_dados.attacks); _ga++) {
                if (is_struct(_dados.attacks[_ga])) {
                    _dados.attacks[_ga].visualDelay = _ga * irandom_range(240, 300);
                    online_animar_confirmacao({ kind: "attack", seat: _mensagem.seat, payload: _dados.attacks[_ga] });
                }
            }
        }
        if (variable_struct_exists(_dados, "counter") && is_struct(_dados.counter))
            online_animar_confirmacao({ kind: "attack", seat: 1 - _mensagem.seat, payload: _dados.counter });
        if (instance_exists(_origem_habilidade)) {
            var _nome_habilidade = "HABILIDADE";
            if (variable_struct_exists(_dados, "ability")) {
                switch (_dados.ability) {
                    case "golpe_duplo": _nome_habilidade = "GOLPE DUPLO"; break;
                    case "sombra_translucida": _nome_habilidade = "SOMBRA TRANSLÚCIDA"; break;
                    case "ferida_exposta": _nome_habilidade = "FERIDA EXPOSTA"; break;
                    case "imitacao": _nome_habilidade = "IMITAÇÃO"; break;
                    case "digestao": _nome_habilidade = "DIGESTÃO"; break;
                    case "carnica_frenetica": _nome_habilidade = "CARNIÇA FRENÉTICA"; break;
                    case "visao_do_veu": _nome_habilidade = "VISÃO DO VÉU"; break;
                    default: _nome_habilidade = string_upper(string_replace_all(_dados.ability, "_", " ")); break;
                }
            }
            if (variable_struct_exists(_dados, "ability")) apresentar_ativacao_habilidade(_origem_habilidade, _dados.ability);
        }
        return;
    }
    if (_mensagem.kind == "use_construction") {
        var _construcao_habilidade = online_encontrar_construcao_campo(_dados.cardId);
        if (instance_exists(_construcao_habilidade))
            mostrar_feedback("DRENOU SANGUE", _construcao_habilidade.x, _construcao_habilidade.y - 38, c_red, 55);
        return;
    }
    if (_mensagem.kind == "end_turn") {
        var _fim_turno_proprio = _mensagem.seat == global.online_assento;
        mostrar_feedback(_fim_turno_proprio ? "VOCÊ PASSOU O TURNO" : "ADVERSÁRIO PASSOU O TURNO",
            room_width / 2, room_height / 2, _fim_turno_proprio ? c_aqua : c_red, 105);
        tocar_som_variado("encaixe", 0.38, random_range(0.82, 0.94));
        var _eventos_sono = variable_struct_exists(_dados, "sleepEvents") && is_array(_dados.sleepEvents) ? _dados.sleepEvents : [];
        for (var _se = 0; _se < array_length(_eventos_sono); _se++) {
            var _evento_sono = _eventos_sono[_se];
            var _carta_sono = online_encontrar_carta_campo(_evento_sono.cardId);
            var _sx = instance_exists(_carta_sono) ? _carta_sono.x : room_width / 2;
            var _sy = instance_exists(_carta_sono) ? _carta_sono.y : room_height / 2;
            var _ctx_sono = { carta: _carta_sono, px: _sx, py: _sy, acordou: _evento_sono.woke };
            rolar_dado_visual(_sx, _sy + 42, _sx, _sy - 44, 2, _evento_sono.coin,
                method(_ctx_sono, function(_ignorado) {
                    mostrar_feedback(acordou ? "ACORDOU" : "CONTINUA DORMINDO", px, py - 54, acordou ? c_aqua : c_blue, 62);
                }), 0, _se * 90, 105);
        }


        var _eventos_loucura = variable_struct_exists(_dados, "madnessEvents") && is_array(_dados.madnessEvents) ? _dados.madnessEvents : [];
        for (var _me = 0; _me < array_length(_eventos_loucura); _me++) {
            var _evento_loucura = _eventos_loucura[_me];
            var _carta_louca = online_encontrar_carta_campo(_evento_loucura.cardId);
            var _alvo_loucura = variable_struct_exists(_evento_loucura, "targetId")
                ? online_encontrar_carta_campo(_evento_loucura.targetId) : noone;
            var _lx = instance_exists(_carta_louca) ? _carta_louca.x : room_width / 2;
            var _ly = instance_exists(_carta_louca) ? _carta_louca.y : room_height / 2;
            var _atraso_loucura = _me * 190;
            rolar_dado_visual(_lx, _ly + 50, _lx, _ly - 48, 4, _evento_loucura.result, noone, 0, _atraso_loucura, 112);
            if (_evento_loucura.kind == "self" || _evento_loucura.kind == "ally") {
                if (_evento_loucura.kind == "ally" && variable_struct_exists(_evento_loucura, "noTarget") && _evento_loucura.noTarget) {
                    mostrar_feedback("LOUCURA: SEM ALVO ALIADO", _lx, _ly - 62, c_gray, 82);
                } else if (instance_exists(_alvo_loucura)) {
                    var _rolagens_loucura = variable_struct_exists(_evento_loucura, "damageRolls") && is_array(_evento_loucura.damageRolls) ? _evento_loucura.damageRolls : [];
                    for (var _md = 0; _md < array_length(_rolagens_loucura); _md++) {
                        var _offset_loucura = (_md - (array_length(_rolagens_loucura) - 1) * 0.5) * 70;
                        rolar_dado_visual(_lx, _ly, _alvo_loucura.x + _offset_loucura, _alvo_loucura.y - 34,
                            _evento_loucura.die, _rolagens_loucura[_md], noone, 0, _atraso_loucura + 70 + _md * 60, 108);
                    }
                    _alvo_loucura.vida = max(0, _alvo_loucura.vida - _evento_loucura.damage);
                    aplicar_flash_dano(_alvo_loucura, 30, _carta_louca);
                    mostrar_dano_tropa(_alvo_loucura, _evento_loucura.damage);
                    mostrar_feedback(_evento_loucura.kind == "self" ? "LOUCURA: FERIU A SI MESMA" : "LOUCURA: ATACOU ALIADO",
                        _alvo_loucura.x, _alvo_loucura.y - 58, c_purple, 92);
                }
            } else if (_evento_loucura.kind == "castle") {
                var _lado_loucura = online_lado_do_assento(_evento_loucura.seat);
                causar_dano_castelo(_lado_loucura, _evento_loucura.damage);
                mostrar_feedback("LOUCURA: ATACOU O PRÓPRIO CASTELO", _lx, _ly - 62, c_red, 100);
            } else if (_evento_loucura.kind == "retreat") {
                mostrar_feedback(_evento_loucura.moved ? "LOUCURA: RECUOU" : "LOUCURA: RECUO BLOQUEADO", _lx, _ly - 62, c_purple, 88);
            } else if (_evento_loucura.kind == "no_defense") {
                mostrar_feedback("LOUCURA: SEM DEFESA", _lx, _ly - 62, c_yellow, 100);
            }
        }

        if (variable_struct_exists(_dados, "conditionEvents") && is_array(_dados.conditionEvents)) {
            for (var _ce = 0; _ce < array_length(_dados.conditionEvents); _ce++) {
                var _evento_condicao = _dados.conditionEvents[_ce];
                var _alvo_condicao = online_encontrar_carta_campo(_evento_condicao.cardId);
                if (!instance_exists(_alvo_condicao)) continue;
                var _cura_condicao = _evento_condicao.kind == "heal";
                var _valor_condicao = max(0, _evento_condicao.amount);
                if (_cura_condicao) {
                    _alvo_condicao.vida = min(_alvo_condicao.vida_maxima, _alvo_condicao.vida + _valor_condicao);
                    mostrar_feedback("+" + string(_valor_condicao) + " VIDA", _alvo_condicao.x,
                        _alvo_condicao.y - 48, c_lime, 75);
                } else {
                    _alvo_condicao.vida = max(0, _alvo_condicao.vida - _valor_condicao);
                    aplicar_flash_dano(_alvo_condicao, 24, noone);
                    mostrar_dano_tropa(_alvo_condicao, _valor_condicao);
                    mostrar_feedback(string_upper(_evento_condicao.condition), _alvo_condicao.x,
                        _alvo_condicao.y - 58, c_purple, 72);
                }
            }
        }

        var _eventos_artilharia = variable_struct_exists(_dados, "artillery") && is_array(_dados.artillery)
            ? _dados.artillery : [];
        for (var _ar = 0; _ar < array_length(_eventos_artilharia); _ar++) {
            var _evento_ar = _eventos_artilharia[_ar];
            var _torre_ar = online_encontrar_construcao_campo(_evento_ar.cardId);
            var _alvo_ar = online_encontrar_carta_campo(_evento_ar.targetId);
            if (instance_exists(_torre_ar) && instance_exists(_alvo_ar)) {
                rolar_dado_visual(_torre_ar.x, _torre_ar.y, _alvo_ar.x, _alvo_ar.y - 35, 6,
                    _evento_ar.damage, noone, 0, _ar * 95, 112);
                mostrar_feedback("ARTILHARIA " + string(_evento_ar.damage),
                    _alvo_ar.x, _alvo_ar.y - 50, c_yellow, 80);
            }
        }
        return;
    }
    if (_mensagem.kind == "play_spell" || _mensagem.kind == "play_item"
        || _mensagem.kind == "play_trap" || _mensagem.kind == "activate_trap"
        || _mensagem.kind == "play_effect") {
        if(_mensagem.kind=="play_spell") tocar_som_magia(variable_struct_exists(_dados,"effect")?_dados.effect:"arcana");
        var _alvo_especial = noone;
        if (variable_struct_exists(_dados, "targetId")) {
            _alvo_especial = online_encontrar_carta_campo(_dados.targetId);
            if (!instance_exists(_alvo_especial)) _alvo_especial = online_encontrar_construcao_campo(_dados.targetId);
        }
        if (_mensagem.kind=="play_spell" && instance_exists(_alvo_especial)
            && (!variable_struct_exists(_dados,"effect") || _dados.effect!="bola_fogo")) {
            array_push(obj_controlador.ligacoes_visuais, {x1:room_width/2,
                y1:(_mensagem.seat==global.online_assento)?obj_controlador.mao_y:25,
                x2:_alvo_especial.x,y2:_alvo_especial.y,cor:c_aqua,t:0,
                raio:max(40,sprite_get_width(_alvo_especial.sprite_index)*abs(_alvo_especial.image_xscale)*0.65)});
            if(array_length(obj_controlador.ligacoes_visuais)>12) array_delete(obj_controlador.ligacoes_visuais,0,1);
        }
        var _fx = instance_exists(_alvo_especial) ? _alvo_especial.x : room_width / 2;
        var _fy = instance_exists(_alvo_especial) ? _alvo_especial.y - 45 : room_height / 2;
        if (_mensagem.kind == "play_effect" && variable_struct_exists(_dados, "category")
            && (_dados.category == "bencao" || _dados.category == "maldicao")) {
            var _funcao_ritual_online = online_funcao_carta_por_id(_dados.definitionId);
            var _nome_ritual_online = "EFEITO";
            if (_funcao_ritual_online != noone) _nome_ritual_online = _funcao_ritual_online().nome;
            iniciar_animacao_bencao_maldicao(_dados.category, _nome_ritual_online);
        } else if (_mensagem.kind != "play_item") {
            tocar_som_variado("encaixe", 0.34, 1);
        }
        if (_mensagem.kind == "play_item" && instance_exists(_alvo_especial) && variable_struct_exists(_dados, "definitionId")) {
            var _funcao_item_online = online_funcao_carta_por_id(_dados.definitionId);
            if (_funcao_item_online != noone) {
                var _dados_item_online = _funcao_item_online();
                if (_dados_item_online.categoria != "item_equipavel") tocar_som_variado("abrir", 0.28);
                var _indice_equipado = variable_struct_exists(_dados, "equipment") && is_array(_dados.equipment)
                    ? array_length(_dados.equipment) - 1 : -1;
                criar_animacao_item(variable_struct_exists(_dados_item_online, "sprite_carta") ? _dados_item_online.sprite_carta : noone, room_width / 2,
                    (_mensagem.seat == global.online_assento) ? room_height - 40 : 40, _alvo_especial.x, _alvo_especial.y, c_aqua,
                    _dados_item_online.categoria == "item_equipavel" ? _alvo_especial : noone,
                    noone, _indice_equipado, _dados.definitionId);
            }
        }
        if (_mensagem.kind == "play_spell" && variable_struct_exists(_dados, "effect") && _dados.effect == "bola_fogo") {
            var _origem_fogo_y = (_mensagem.seat == global.online_assento) ? room_height - 30 : 30;
            var _projetil_online = instance_create_layer(room_width / 2, _origem_fogo_y, "Instances", obj_bola_fogo_projetil);
            _projetil_online.origem_x = room_width / 2; _projetil_online.origem_y = _origem_fogo_y;
            _projetil_online.destino_x = _fx; _projetil_online.destino_y = _fy + 45;
            audio_play_sound(snd_bola_fogo_fogo, 1, false, 0.55, 0, random_range(0.92, 1.08));
            _projetil_online.som_voo = audio_play_sound(snd_bola_fogo_voo, 1, false, 0.5, 0, random_range(0.95, 1.05));
        }
        var _texto = "CARTA USADA";
        var _cor = c_aqua;
        if (_mensagem.kind == "play_item") _texto = variable_struct_exists(_dados, "equipment") ? "EQUIPADO" : "ITEM USADO";
        else if (_mensagem.kind == "play_trap") { _texto = "ARMADILHA POSICIONADA"; _cor = c_purple; }
        else if (_mensagem.kind == "activate_trap") { _texto = "ARMADILHA ATIVADA"; _cor = c_red; }
        else if (_mensagem.kind == "play_effect") {
            if (variable_struct_exists(_dados, "category") && _dados.category == "maldicao")
                _texto = (_dados.targetSeat == global.online_assento) ? "MALDIÇÃO RECEBIDA" : "MALDIÇÃO NO ADVERSÁRIO";
            else _texto = "BÊNÇÃO ATIVA";
            _cor = (_dados.category == "maldicao") ? c_purple : c_lime;
        } else if (variable_struct_exists(_dados, "copiedDefinitionId")) _texto = "REFRAÇÃO CRIADA";
        else if (variable_struct_exists(_dados, "effect") && _dados.effect == "eutanasia") { _texto = "EUTANÁSIA"; _cor = c_red; }
        else if (variable_struct_exists(_dados, "condition")) _texto = string_upper(_dados.condition);
        if (_mensagem.kind == "activate_trap")
            apresentacao_enfileirar(evento_feedback_criar(_texto, _fx, _fy, _cor, 55), 8);
        else mostrar_feedback(_texto, _fx, _fy, _cor, 55);

        if (_mensagem.kind == "play_spell" && variable_struct_exists(_dados, "effect") && _dados.effect == "choque"
            && instance_exists(_alvo_especial) && variable_struct_exists(_dados, "damage")) {
            _alvo_especial.vida = max(0, _alvo_especial.vida - _dados.damage);
            aplicar_flash_dano(_alvo_especial, 26, noone);
            mostrar_dano_tropa(_alvo_especial, _dados.damage);
            mostrar_feedback((_dados.coin == 1 ? "CARA: PARALISADA" : "COROA: ELETROCUTADA"), _fx, _fy - 44, c_yellow, 72);
        }
        if (_mensagem.kind == "play_spell" && variable_struct_exists(_dados, "effect") && _dados.effect == "eutanasia"
            && instance_exists(_alvo_especial)) {
            _alvo_especial.vida = 0;
            aplicar_flash_dano(_alvo_especial, 34, noone);
            mostrar_feedback("TROPA DESTRUÍDA", _fx, _fy - 44, c_red, 82);
        }
        if (_mensagem.kind == "activate_trap" && variable_struct_exists(_dados, "definitionId")) {
            var _funcao_armadilha = online_funcao_carta_por_id(_dados.definitionId);
            var _slot_armadilha = noone;
            if (variable_struct_exists(_dados, "lane") && variable_struct_exists(_dados, "position"))
                _slot_armadilha = buscar_slot(online_lane_local(_dados.lane), online_posicao_local(_dados.position));
            var _ponto_armadilha = _slot_armadilha != noone ? _slot_armadilha : _alvo_especial;
            if (_funcao_armadilha != noone && instance_exists(_ponto_armadilha)) {
                var _dados_armadilha = _funcao_armadilha();
                revelar_armadilha_visual(_dados_armadilha.sprite_carta, _ponto_armadilha.x, _ponto_armadilha.y);
            }
        }
        if (_mensagem.kind == "activate_trap" && instance_exists(_alvo_especial)
            && variable_struct_exists(_dados, "damage") && _dados.damage > 0) {
            _alvo_especial.vida = max(0, _alvo_especial.vida - _dados.damage);
            apresentacao_enfileirar(evento_partida_criar("impacto_tropa", {
                atacante: noone, alvo: _alvo_especial, dano: _dados.damage, defesa: 0,
                critico: false, texto: "", cor: c_red, x: _alvo_especial.x, y: _alvo_especial.y
            }), 8);
        }
        var _eventos_destrocos = variable_struct_exists(_dados, "damageEvents") && is_array(_dados.damageEvents) ? _dados.damageEvents : [];
        for (var _de = 0; _de < array_length(_eventos_destrocos); _de++) {
            var _evento_destroco = _eventos_destrocos[_de];
            var _alvo_destroco = online_encontrar_carta_campo(_evento_destroco.cardId);
            if (!instance_exists(_alvo_destroco)) continue;
            rolar_dado_visual(_alvo_destroco.x, _alvo_destroco.y + 45, _alvo_destroco.x, _alvo_destroco.y - 30,
                4, _evento_destroco.damage, noone, 0, _de * irandom_range(55, 75), 108);
            _alvo_destroco.vida = max(0, _alvo_destroco.vida - _evento_destroco.damage);
            aplicar_flash_dano(_alvo_destroco, 28, noone);
            mostrar_dano_tropa(_alvo_destroco, _evento_destroco.damage);
        }
        if (variable_struct_exists(_dados, "damageRolls") && is_array(_dados.damageRolls) && array_length(_eventos_destrocos) == 0) {
            var _lados = 6;
            if (variable_struct_exists(_dados, "effect") && _dados.effect == "bola_fogo") _lados = 8;
            for (var d = 0; d < array_length(_dados.damageRolls); d++) {
                rolar_dado_visual(_fx - 20 + d * 40, _fy + 55, _fx - 20 + d * 40, _fy,
                    _lados, _dados.damageRolls[d], noone, 0, d * irandom_range(48, 66), 102 + irandom_range(-5, 16));
            }
        }
        if (variable_struct_exists(_dados, "roll") && _dados.effect == "dados_manipulados")
            rolar_dado_visual(_fx, _fy + 55, _fx, _fy, 4, _dados.roll, noone, 0, 0, 55);

        // Efeitos declarativos chegam como uma sequência de eventos do servidor.
        // Cada evento recebe sua própria resposta visual antes do estado definitivo.
        var _eventos_declarativos = variable_struct_exists(_dados, "declarativeEvents")
            && is_array(_dados.declarativeEvents) ? _dados.declarativeEvents : [];
        for (var _edi = 0; _edi < array_length(_eventos_declarativos); _edi++) {
            var _evento_decl = _eventos_declarativos[_edi];
            if (!is_struct(_evento_decl) || !variable_struct_exists(_evento_decl, "tipo")) continue;
            var _alvo_decl = variable_struct_exists(_evento_decl, "targetId")
                ? online_encontrar_carta_campo(_evento_decl.targetId) : noone;
            var _dx_decl = instance_exists(_alvo_decl) ? _alvo_decl.x : room_width / 2;
            var _dy_decl = instance_exists(_alvo_decl) ? _alvo_decl.y - 48 : room_height / 2;
            _dy_decl -= _edi * 15;

            switch (_evento_decl.tipo) {
                case "dano":
                    var _dano_decl = variable_struct_exists(_evento_decl, "valor") ? _evento_decl.valor : 0;
                    if (instance_exists(_alvo_decl) && _dano_decl > 0) {
                        _alvo_decl.vida = max(0, _alvo_decl.vida - _dano_decl);
                        aplicar_flash_dano(_alvo_decl, 28, noone);
                        mostrar_dano_tropa(_alvo_decl, _dano_decl);
                    }
                    mostrar_feedback("DANO " + string(_dano_decl), _dx_decl, _dy_decl, c_red, 72);
                break;

                case "cura":
                    var _cura_decl = variable_struct_exists(_evento_decl, "valor") ? _evento_decl.valor : 0;
                    if (instance_exists(_alvo_decl) && _cura_decl > 0)
                        _alvo_decl.vida = min(_alvo_decl.vida_maxima, _alvo_decl.vida + _cura_decl);
                    mostrar_feedback("+" + string(_cura_decl) + " VIDA", _dx_decl, _dy_decl, c_lime, 72);
                break;

                case "vida_maxima":
                    var _max_decl = variable_struct_exists(_evento_decl, "valor") ? _evento_decl.valor : 0;
                    if (instance_exists(_alvo_decl)) _alvo_decl.vida_maxima = max(1, _alvo_decl.vida_maxima + _max_decl);
                    mostrar_feedback("VIDA MÁX " + ((_max_decl >= 0) ? "+" : "") + string(_max_decl),
                        _dx_decl, _dy_decl, c_aqua, 76);
                break;

                case "condicao":
                    var _aplicou_decl = !variable_struct_exists(_evento_decl, "applied") || _evento_decl.applied;
                    var _nome_cond_decl = variable_struct_exists(_evento_decl, "chave")
                        ? string_upper(string_replace_all(_evento_decl.chave, "_", " ")) : "CONDIÇÃO";
                    if (variable_struct_exists(_evento_decl, "dano") && _evento_decl.dano > 0
                        && instance_exists(_alvo_decl)) {
                        _alvo_decl.vida = max(0, _alvo_decl.vida - _evento_decl.dano);
                        aplicar_flash_dano(_alvo_decl, 26, noone);
                        mostrar_dano_tropa(_alvo_decl, _evento_decl.dano);
                    }
                    if (variable_struct_exists(_evento_decl, "coin"))
                        rolar_dado_visual(_dx_decl, _dy_decl + 60, _dx_decl, _dy_decl + 18,
                            2, _evento_decl.coin, noone, 0, _edi * 48, 72);
                    mostrar_feedback(_aplicou_decl ? _nome_cond_decl : "EFEITO BLOQUEADO",
                        _dx_decl, _dy_decl, _aplicou_decl ? c_purple : c_gray, 76);
                break;

                case "destruir":
                    if (instance_exists(_alvo_decl)) {
                        _alvo_decl.vida = 0;
                        aplicar_flash_dano(_alvo_decl, 34, noone);
                    }
                    mostrar_feedback("TROPA DESTRUÍDA", _dx_decl, _dy_decl, c_red, 88);
                break;

                case "comprar":
                    var _compra_decl = variable_struct_exists(_evento_decl, "quantidade") ? _evento_decl.quantidade : 1;
                    mostrar_feedback("COMPROU " + string(_compra_decl) + " CARTA(S)",
                        room_width / 2, (_mensagem.seat == global.online_assento) ? room_height - 92 : 92,
                        c_aqua, 72);
                break;

                case "recurso":
                    var _qtd_recurso_decl = variable_struct_exists(_evento_decl, "quantidade") ? _evento_decl.quantidade : 1;
                    var _nome_recurso_decl = variable_struct_exists(_evento_decl, "chave")
                        ? string_upper(_evento_decl.chave) : "RECURSO";
                    mostrar_feedback("+" + string(_qtd_recurso_decl) + " " + _nome_recurso_decl,
                        room_width / 2, (_mensagem.seat == global.online_assento) ? room_height - 92 : 92,
                        c_lime, 72);
                break;
            }
        }
        if (array_length(_eventos_declarativos) > 0)
            online_adicionar_atraso_visual(75 + array_length(_eventos_declarativos) * 35);
        return;
    }

    if (_mensagem.kind == "use_item_ability") {
        tocar_som_magia(_dados.spell);
        var _grimorio_origem = online_encontrar_carta_campo(_dados.cardId);
        var _grimorio_alvo = variable_struct_exists(_dados, "targetId")
            ? online_encontrar_carta_campo(_dados.targetId) : noone;
        var _gx = room_width / 2;
        var _gy = room_height / 2;
        if (instance_exists(_grimorio_origem)) { _gx = _grimorio_origem.x; _gy = _grimorio_origem.y; }
        if (instance_exists(_grimorio_alvo)) { _gx = _grimorio_alvo.x; _gy = _grimorio_alvo.y; }
        if (_dados.spell == "raio" && _dados.roll > 0) {
            rolar_dado_visual(_grimorio_origem.x, _grimorio_origem.y, _gx, _gy - 42, 4, _dados.roll, noone, 0, 0, 55);
            mostrar_feedback("RAIO: " + string(_dados.damage) + " DANO", _gx, _gy - 52, c_aqua, 60);
        } else if (_dados.spell == "escudo") {
            mostrar_feedback("+2 DEF MAGICA", _gx, _gy - 45, c_aqua, 60);
        } else mostrar_feedback("CURAZINHA +1", _gx, _gy - 45, c_lime, 60);
        return;
    }

    if (_mensagem.kind == "remove_item" || _mensagem.kind == "transfer_item") {
        var _origem_item = online_encontrar_carta_campo(_dados.cardId);
        var _destino_item = variable_struct_exists(_dados, "targetId")
            ? online_encontrar_carta_campo(_dados.targetId) : noone;
        var _texto_item = (_mensagem.kind == "transfer_item") ? "ITEM TRANSFERIDO" : "ITEM PARA A MAO";
        var _x_item = room_width / 2;
        var _y_item = room_height / 2;
        if (instance_exists(_origem_item)) { _x_item = _origem_item.x; _y_item = _origem_item.y; }
        if (instance_exists(_destino_item)) { _x_item = _destino_item.x; _y_item = _destino_item.y; }
        if (_mensagem.kind == "transfer_item" && instance_exists(_origem_item) && instance_exists(_destino_item)) {
            var _funcao_item_anim = online_funcao_carta_por_id(_dados.itemDefinitionId);
            if (_funcao_item_anim != noone) {
                var _dados_item_anim = _funcao_item_anim();
                var _indice_destino = variable_struct_exists(_dados, "destinationEquipment") && is_array(_dados.destinationEquipment)
                    ? array_length(_dados.destinationEquipment) - 1 : -1;
                criar_animacao_item(variable_struct_exists(_dados_item_anim, "sprite_carta")
                    ? _dados_item_anim.sprite_carta : noone,
                    _origem_item.x, _origem_item.y, _destino_item.x, _destino_item.y, c_aqua, _destino_item,
                    noone, _indice_destino, _dados.itemDefinitionId);
            }
        }
        mostrar_feedback(_texto_item, _x_item, _y_item - 45, c_aqua, 50);
        return;
    }

    if (_mensagem.kind == "move_troop") {
        if (variable_struct_exists(_dados, "movementPrevented") && _dados.movementPrevented) {
            mostrar_feedback("ARMADILHA PRONTA", room_width / 2, room_height / 2, c_purple, 60);
            return;
        }
        var _movida = online_encontrar_carta_campo(_dados.cardId);
        if (instance_exists(_movida)) mostrar_feedback(_dados.direction == "advance" ? "AVANÇOU" : "RECUOU", _movida.x, _movida.y - 35, c_aqua, 38);
        return;
    }
    if (_mensagem.kind != "attack" && _mensagem.kind != "choose_critical") return;
    apresentacao_animar_ataque_confirmado(_mensagem.kind, _dados);
}

function online_sincronizar_condicoes(_carta, _registro) {
    var _anteriores = _carta.condicoes;
    _carta.condicoes = [];
    if (variable_struct_exists(_registro, "conditions") && is_array(_registro.conditions)) {
        for (var i = 0; i < array_length(_registro.conditions); i++) {
            var _estado = _registro.conditions[i];
            array_push(_carta.condicoes, { tipo: _estado.type, turnos: _estado.turns, dano: _estado.power });
        }
    } else if (_registro.condition != "") {
        array_push(_carta.condicoes, { tipo: _registro.condition,
            turnos: variable_struct_exists(_registro, "conditionTurns") ? _registro.conditionTurns : 0,
            dano: variable_struct_exists(_registro, "conditionPower") ? _registro.conditionPower : 0 });
    }
    for (var i = 0; i < array_length(_carta.condicoes); i++) {
        var _atual = _carta.condicoes[i];
        var _ja_visivel = false;
        for (var j = 0; j < array_length(_anteriores); j++) {
            if (_anteriores[j].tipo == _atual.tipo && _anteriores[j].turnos >= _atual.turnos) {
                _ja_visivel = true;
                break;
            }
        }
        if (!_ja_visivel) {
            _carta.efeito_visual_tipo = _atual.tipo;
            _carta.efeito_timer = 18;
        }
    }
    sincronizar_condicao_principal(_carta);
}

function online_peca_historico(_id) {
    if (!is_string(_id) || _id == "") return noone;
    var _peca = online_encontrar_carta_campo(_id);
    if (!instance_exists(_peca)) _peca = online_encontrar_construcao_campo(_id);
    return _peca;
}

function online_relato_acao(_mensagem, _origem, _destino, _resumo) {
    var _d = _mensagem.payload;
    var _nome = instance_exists(_origem) ? _origem.nome_carta : "";
    var _oculta = tropa_oculta_nevoa(_origem);
    if (_oculta) _nome = "Tropa na névoa";
    var _alvo = instance_exists(_destino) ? _destino.nome_carta : "";
    if (tropa_oculta_nevoa(_destino)) _alvo = "tropa na névoa";
    if (_d[$ "target"] == "castle") _alvo = "o castelo";
    if (_alvo == "" && is_string(_d[$ "targetId"]) && _d.targetId != "") _alvo = "o alvo";
    var _em = _alvo == "" ? "" : " em " + _alvo;
    var _carta = "";
    if (is_string(_d[$ "definitionId"])) {
        var _def = online_funcao_carta_por_id(_d.definitionId);
        if (_def != noone) _carta = _def().nome;
    }
    var _texto = _resumo;
    var _dano = is_real(_d[$ "damage"]);
    switch (_mensagem.kind) {
        case "play_spell": case "play_item": case "activate_trap":
            if (_carta != "") {
                _texto = _carta + _em;
                if (_dano && _alvo != "") _texto = _carta + " atingiu " + _alvo;
            }
            break;
        case "use_ability": case "use_item_ability": case "use_construction":
            var _hab = obter_nome_exibicao_habilidade(_d[$ "ability"]);
            if (_d[$ "ability"] == "hemodrenario") _hab = "Hemodrenário";
            if (_d[$ "ability"] == "grimorio_iniciante") _hab = "Grimório (" + string(_d.spell) + ")";
            _texto = (_nome == "" ? "Tropa" : _nome) + " usou " + (_oculta ? "uma habilidade" : _hab) + _em;
            if (_d[$ "ability"] == "grimorio_iniciante" && _d.spell != "raio") _dano = false;
            if (is_bool(_d[$ "success"])) _texto += _d.success ? " e venceu a disputa" : " e perdeu a disputa";
            break;
        case "attack": case "choose_critical":
            if (_nome != "") {
                _texto = _nome + (_d[$ "critical"] == true ? " acertou um crítico" : " atacou");
                if (_alvo != "") _texto += (_d[$ "critical"] == true ? " em " : " ") + _alvo;
                if (_d[$ "hit"] == false && variable_struct_exists(_d,"hit")) _texto += " e errou";
            }
            break;
        case "play_troop": case "play_construction": case "evolve_troop":
            if (_carta != "") _texto += " — " + (_oculta ? "tropa na névoa" : _carta);
            break;
        case "choose_mitosis": _texto = "O segundo Slimet ocupou a casa escolhida"; break;
        case "move_troop": if (_nome != "") _texto = _nome + " — " + _resumo; break;
    }
    if (_d[$ "illusion"] == true) _texto += " · ilusão impediu o ataque";
    if (is_real(_d[$ "maxLife"]) && _d[$ "ability"] == "digestao")
        _texto += " · vida máxima " + string(_d.maxLife);
    if (_d[$ "effect"] == "cura" && is_real(_d[$ "targetLife"])) _texto += " · vida final " + string(_d.targetLife);
    if (is_string(_d[$ "restoredResource"])) _texto += " · recuperou " + nome_recurso_exibicao(_d.restoredResource, 1);
    if (_dano) _texto += " · " + string(_d.damage) + " de dano";
    if (_d[$ "destroyed"] == true) _texto += " · alvo destruído";
    else if (is_string(_d[$ "condition"]) && _d.condition != "")
        _texto += " · " + obter_config_condicao(_d.condition).nome;
    if (is_real(_d[$ "attackerRoll"]) && is_real(_d[$ "defenderRoll"]))
        _texto += " (" + string(_d.attackerRoll) + " contra " + string(_d.defenderRoll) + ")";
    return _texto;
}

function registrar_historico_online(_mensagem) {
    var _dados = _mensagem.payload;
    var _acao = "";
    switch (_mensagem.kind) {
        case "play_troop": _acao = "Tropa convocada"; break;
        case "play_construction": _acao = "Construção colocada"; break;
        case "move_troop":
            if (variable_struct_exists(_dados, "movementPrevented") && _dados.movementPrevented) _acao = "Movimento impedido";
            else _acao = variable_struct_exists(_dados, "direction") && _dados.direction == "retreat" ? "Tropa recuou" : "Tropa avançou";
            break;
        case "attack": _acao = "Ataque declarado"; break;
        case "choose_critical": _acao = "Crítico resolvido"; break;
        case "play_spell": _acao = "Magia usada"; break;
        case "play_item": _acao = "Item usado"; break;
        case "use_ability": case "use_item_ability": case "use_construction": _acao = "Habilidade usada"; break;
        case "choose_mitosis": _acao = "Mitose"; break;
        case "end_turn": _acao = "Turno encerrado"; break;
        case "remove_item": _acao = "Item devolvido à mão"; break;
        case "transfer_item": _acao = "Equipamento transferido"; break;
        case "evolve_troop": _acao = "Tropa evoluída"; break;
        case "activate_trap": _acao = "Armadilha ativada"; break;
    }
    if (_acao != "") {
        var _movida = noone;
        if (_mensagem.kind == "move_troop" && _acao != "Movimento impedido" && variable_struct_exists(_dados, "cardId"))
            _movida = online_encontrar_carta_campo(_dados.cardId);
        if (_mensagem.kind != "end_turn")
            registrar_jogada_recente(online_lado_do_assento(_mensagem.seat), _acao,
                variable_struct_exists(_dados, "lane") ? online_lane_local(_dados.lane) : -1, _movida);
        var _origem = online_peca_historico(_dados[$ "cardId"] ?? _dados[$ "instanceId"]);
        var _destino = online_peca_historico(_dados[$ "targetId"]);
        var _refs = [];
        if (instance_exists(_origem) && _origem.object_index == obj_carta && !tropa_oculta_nevoa(_origem)) array_push(_refs, _origem);
        if (instance_exists(_destino) && _destino.object_index == obj_carta && !tropa_oculta_nevoa(_destino)) array_push(_refs, _destino);
        debug_combate(online_relato_acao(_mensagem, _origem, _destino, _acao) + ".", _refs, online_lado_do_assento(_mensagem.seat));
    }
    if (variable_struct_exists(_dados, "conditionEvents") && is_array(_dados.conditionEvents)) {
        for (var i = 0; i < array_length(_dados.conditionEvents); i++) {
            var _evento = _dados.conditionEvents[i];
            var _carta = online_encontrar_carta_campo(_evento.cardId);
            var _nome = instance_exists(_carta) && !tropa_oculta_nevoa(_carta) ? _carta.nome_carta : "Tropa";
            debug_combate(_nome + " · " + obter_config_condicao(_evento.condition).nome + ", " + string(_evento.amount)
                + (_evento.kind == "heal" ? " de cura." : " de dano."));
        }
    }
}

// O estado do terreno e sua carta no slot devem acompanhar o mesmo snapshot.
function online_sincronizar_terreno_visual(_terreno_id) {
    var _slot=instance_find(obj_slot_terreno,0);
    if(!instance_exists(_slot)) return;
    var _visual=_slot.terreno_atual;
    if(_terreno_id=="") {
        if(instance_exists(_visual)) instance_destroy(_visual);
        _slot.terreno_atual=noone;_slot.ocupado=false;
        return;
    }
    var _funcao=online_funcao_carta_por_id(_terreno_id);
    if(_funcao==noone) return;
    if(instance_exists(_visual) && variable_instance_exists(_visual,"online_terreno_id")
        && _visual.online_terreno_id==_terreno_id) {
        _slot.ocupado=true;
        return;
    }
    var _dados=_funcao();
    if(instance_exists(_visual)) instance_destroy(_visual);
    _visual=instance_create_layer(_slot.x,_slot.y,"Instances",obj_terreno_ativo);
    _visual.online_terreno_id=_terreno_id;
    _visual.dados_carta=_dados;
    _visual.sprite_index=sprite_exists(_dados.sprite_carta)?_dados.sprite_carta:spr_carta_placeholder;
    _visual.escala_base=global.TERRENO_LARGURA_ALVO/sprite_get_height(_visual.sprite_index);
    _visual.entrando=false;_visual.image_angle=90;
    _visual.origem_x=_slot.x;_visual.origem_y=_slot.y;
    _visual.destino_x=_slot.x;_visual.destino_y=_slot.y;
    _slot.terreno_atual=_visual;_slot.ocupado=true;
}
