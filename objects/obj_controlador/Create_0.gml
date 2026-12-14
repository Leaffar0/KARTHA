// =============================================================================
// obj_controlador — Create Event
// Configuração inicial do jogo: tamanhos padrão, baralho, deck, estado de turno.
// =============================================================================

#region Configuração global (tamanhos e debug)
global.CARTA_LARGURA = 80;
global.CARTA_ALTURA = 107;
global.RECURSO_LARGURA = 50;
global.MOEDA_LARGURA = 50;
global.ESCALA_TEXTO_CARTA = 0.60; // baixa esse número pra diminuir TODO texto das cartas sem arte
global.ESCALA_TEXTO_ATK = 0.75; // diminui esse número pra encolher só o texto de ATK/ATK mágico
global.TERRENO_LARGURA_ALVO = 70; // ajuste esse valor até a carta de terreno caber certinho no slot (largura visual JÁ considerando a rotação de -90°)

// true = mostra no console cada rolagem de dado/moeda e resultado de combate.
// Mude pra false quando quiser jogar sem poluir o console.
global.DEBUG_COMBATE = true;


depth = -10000; // desenha o menu de ação por cima de absolutamente tudo
encontro_sineiro = variable_global_exists("modo_partida") && global.modo_partida == "sineiro";
fileira_sino = 1;
badaladas_sineiro = 0;
encontro_coveiro = variable_global_exists("modo_partida") && global.modo_partida == "coveiro";
modo_partida = (variable_global_exists("modo_partida") && global.modo_partida == "online") ? "online" : "ia";
vida_pos_x = 0.11; // pode ser sobrescrito por carta específica
vida_pos_y = 0.07;

if (modo_partida == "online" && variable_global_exists("online_seed") && global.online_seed > 0) random_set_seed(global.online_seed);
else randomize(); // partidas offline continuam variadas
#endregion

#region Baralho e deck
baralho = catalogo_cartas();

monte = (modo_partida == "online") ? [] : montar_deck(baralho);
monte_inimigo = (modo_partida == "online") ? [] : montar_deck(baralho);
quantidade_inicial = TAMANHO_MAO_INICIAL;
#endregion

#region Mão do jogador
mao = [];
mao_x_centro = room_width / 2;
mao_y = room_height - 100;
espaco_entre_cartas = 90;
hover_atual = noone;
golpe_final_origem = "";
golpe_final_vida = 0;
carta_preview = noone;
carta_do_coveiro = noone;
mostrando_traco = false;

mao_scroll_offset = 0;
mao_scroll_offset_alvo = 0;
mao_scroll_max = 0;
mao_largura_visivel = 400; // ajuste esse valor pro espaço disponível pra mão na sua tela
#endregion

#region Mão do inimigo
mao_inimigo = [];
mao_inimigo_inicial_comprada = false;
#endregion

#region Turno e vida
turno = "preparacao";
vida_jogador = 20;
vida_inimigo = 20;
fila_dano_castelo = [];
dano_castelo_ativo = false;
dano_castelo_dono = "";
dano_castelo_valor = 0;
dano_castelo_timer = 0;
dano_castelo_duracao = 45;
dano_castelo_aplicado = false;
dano_castelo_impacto_timer = 0;
impacto_mesa_inicio = -1000;
cartas_jogadas_no_turno = 0;
max_cartas_por_turno = 1;
itens_usados_este_turno = 0;
troca_item_usada_por_lado = { jogador: false, inimigo: false };
resumos_turno_online = { jogador: noone, inimigo: noone };
detalhes_carta = noone;
detalhes_pagina = 0;
detalhes_total_paginas = 1;
painel_regras_aberto = false;
painel_regras_animacao = 0;
magias_usadas_este_turno = 0;
construcoes_jogadas_este_turno = 0;
terrenos_jogados_este_turno = 0;
primeiro_turno_jogador = true;
primeiro_turno_inimigo = true;
turnos_completos = 0;
mao_inicial_comprada = false; // <-- nova trava

// A IA executa o turno em etapas visíveis, sem revelar a mão do oponente.
ia_ativa = false;
ia_etapa = 0;
ia_tempo_espera = 0;
ia_texto_acao = "";
anuncio_turno_texto = "SEU TURNO";
anuncio_turno_timer = 0;
anuncio_turno_duracao = 75;
onda_turno_timer = 0;
onda_turno_duracao = 42;
visao_veu_revelacao_timer = 0;
animacoes_item = [];
fim_animacao_timer = 0;
fim_animacao_duracao = 90;

// A partida só começa depois que os dois lados disputarem a iniciativa no D20.
disputa_inicial_estado = "aguardando_deck";
disputa_inicial_resultado_jogador = -1;
disputa_inicial_resultado_inimigo = -1;
disputa_inicial_timer = 18;
dado_iniciativa_id = noone;
disputa_inicial_primeiro_escolhido = "";
disputa_inicial_vencedor = "";
partida_iniciada = false;
online_aguardando_turno = false;
online_vencedor = "";
online_fim_saida = false;
online_oponente_saiu = false;
online_recursos_assinatura = "";
online_estado_aplicado_revisao = -1;
if (modo_partida == "online") {
    disputa_inicial_estado = "online_preparar";
    disputa_inicial_primeiro_escolhido = online_lado_do_assento(global.online_primeiro);
}

// Estado transitório de interface e escolhas. Ele vive em um componente único,
// permitindo trocar o roteamento de modais sem ampliar o god object.
ui_modal = controlador_criar_estado_modal();

// Cartas novas: memória da última carta, manipulação de dados e escolhas da Máquina Imã.
ultima_carta_nao_tropa_jogador = noone;
ultima_carta_nao_tropa_inimigo = noone;
dados_manipulados_valor_jogador = 0;
dados_manipulados_usos_jogador = 0;
dados_manipulados_valor_inimigo = 0;
dados_manipulados_usos_inimigo = 0;
dados_manipulados_escolhas = [];
maquina_ima_pendencias = [];
#endregion

#region Recursos
recursos_jogador = [];
recursos_inimigo = [];
max_recursos = 6;
recurso_colocado_no_turno = false;      // 1 recurso por turno, por lado
recurso_colocado_no_turno_inimigo = false;
#endregion

#region Terreno (efeito global no campo de batalha)
terreno_bonus_defesa = 0;
terreno_ativo = "";        // nome do terreno ativo, usado pra efeitos condicionais tipo Cemitério
#endregion

#region Dados / rolagens visuais
rolagens_pendentes = 0;
rolagens_pendentes_timer = 0; // watchdog: força reset se ficar travado tempo demais (ver Step)
#endregion

#region Menu de ação (clicar na tropa em campo)
carta_menu_aberto = noone;
menu_escala = 0;
menu_submenu = "";
menu_opcao_pressionada = -1;
menu_opcao_hover_anim = [];
menu_opcao_press_anim = [];
opcao_hover_index = -1;
tooltip_escala = 0;
tropa_selecionada = noone;
recurso_retirado_no_turno = false;
recurso_retirado_no_turno_inimigo = false;
carregar_configuracoes();
hud_escala_aplicada = 0;
hud_superficie_w = 0;
hud_superficie_h = 0;
hud_deslocamento_esquerda = 160;
hud_deslocamento_direita = 180;
#endregion

#region Evolução
evolucoes_jogador_este_turno = 0;
evolucoes_inimigo_este_turno = 0;
max_evolucoes_por_turno = 1;
#endregion

#region Bençãos e maldições
bencaos_jogador = [];
maldicoes_jogador = [];
bencaos_inimigo = [];
maldicoes_inimigo = [];
max_bencaos_maldicoes = 2;
#endregion

#region Abismo
abismo_jogador = [];
abismo_inimigo = [];
cemiterio_jogador = []; // descarte lógico; a visualização pode ser adicionada depois
cemiterio_inimigo = [];
descarte_jogador = []; // magias e itens consumidos; a pilha visual será ligada a este array
descarte_inimigo = [];
historico_combate = [];
jogada_recente_texto = "";
jogada_recente_lado = "";
jogada_recente_tropa = "";
jogada_recente_tempo = 0;
historico_referencias = [];
max_historico_combate = 80;
historico_pagina = 0;
historico_total_paginas = 1;
debug_montes_guardados = { jogador: noone, inimigo: noone };
#endregion	

#region Tutorial opcional
tutorial_paginas = [
    { titulo: "BEM-VINDO A KARTHA", texto: "O objetivo é reduzir a vida do castelo inimigo a zero. Use suas cartas para formar tropas, criar recursos e controlar as três fileiras." },
    { titulo: "QUEM COMEÇA", texto: "Clique no baralho para comprar 7 cartas: 1 tropa, 2 recursos e 4 cartas aleatórias. Depois, role o D20 para disputar a iniciativa. Em caso de empate, role novamente. Quem vencer escolhe qual lado começa." },
    { titulo: "INTERAÇÃO E SEU TURNO", texto: "Você pode inspecionar o campo, abrir os painéis e reorganizar a mão mesmo durante o turno inimigo. Arraste uma carta entre as outras para mudar sua posição. Jogar cartas e executar ações continua permitido apenas no seu turno." },
    { titulo: "TROPAS E MOVIMENTO", texto: "Cada jogador pode ter no máximo 1 tropa em cada coluna. Se tentar colocar outra na mesma coluna, a carta volta para a mão e aparece o aviso COLUNA OCUPADA. Uma tropa recém-colocada só pode se mover no próximo turno dela. Depois, escolha Avançar ou Recuar; ambos consomem a ação de movimento." },
    { titulo: "COMBATE E CASTELO", texto: "Chegar ao centro não permite atingir o castelo. No centro, a tropa combate inimigos à frente; para atacar uma construção, o castelo ou a vida adversária, precisa avançar mais uma casa até a posição de assalto. Em um 20 natural, escolha entre dobrar os dados originais ou dobrar o resultado deles; modificadores são aplicados depois." },
    { titulo: "BOLA DE FOGO", texto: "Arraste a Bola de Fogo sobre uma tropa inimiga, construção inimiga ou sobre o marcador CASTELO. Ela joga seu D8 após o impacto. Somente tropas podem receber Queimado." },
    { titulo: "AÇÕES E EVOLUÇÃO", texto: "Clique numa tropa no campo para atacar, avançar, recuar, usar habilidade, evoluir ou defender. Evoluções exigem que a tropa tenha sobrevivido pelo menos um turno." },
    { titulo: "CONSTRUÇÕES", texto: "A Torre de Vigia dispara sua artilharia no início do turno. Clique no Hemodrenário para virar um Sangue inimigo e desvirar um recurso seu, uma vez por turno. Somente tropas com Alcance podem atacar construções." },
    { titulo: "MITOSE", texto: "Ao morrer, a tropa com Mitose procura até 2 Slimets na mão ou no baralho. O primeiro ocupa a casa da morte; escolha uma casa adjacente destacada para o segundo. Pressione Esc para devolver o segundo à mão." },
    { titulo: "EFEITOS ATIVOS", texto: "Cada lado pode manter até 2 bênçãos e 2 maldições. Elas aparecem em quatro espaços próprios do tabuleiro: dourado para bênção e vermelho para maldição. Passe o mouse sobre uma carta ativa para ler seu efeito." },
    { titulo: "CONDIÇÕES", texto: "Uma tropa só mantém uma condição por vez. Confusão dá desvantagem e permite contra-ataque em qualquer erro; Adormecer joga uma moeda no início do turno; Berserker dobra apenas o dano original, dá vantagem e +4 DEF. Apodrecer e Regeneração jogam um único D4, que define duração e valor por turno." },
    { titulo: "ITENS E RECURSOS", texto: "No menu de uma tropa equipada, você pode devolver o último item à mão ou transferi-lo para uma tropa aliada com espaço. Cada jogador pode fazer 1 troca por turno, e cada tropa envolvida consome sua ação de item. Clique com o botão direito em um recurso para devolvê-lo à mão; só 1 recurso pode ser retirado por turno." },
    { titulo: "HABILIDADES ESPECIAIS", texto: "Digestão escolhe uma tropa adjacente com menos de 4 de vida ou usa a vítima recém-abatida. Roubo joga D10 quando a tropa é atacada por uma arma: no 10, toma o item se houver espaço. Carniça Frenética paga 2 Sangues e prepara o próximo ataque. Visão do Véu revela a mão inimiga e oferece duas escolhas." },
    { titulo: "COMO USAR MAGIAS", texto: "No seu turno, arraste uma magia da mão até o alvo indicado pela carta. O alvo pode ser uma tropa, construção, recurso ou castelo, dependendo do efeito. Você pode usar até 2 magias por turno e precisa pagar o custo. Se o alvo não for válido, a carta volta para a mão e nenhum recurso é gasto. Magias usadas normalmente vão para o descarte." },
    { titulo: "COMO USAR ARMADILHAS E ITENS", texto: "Arraste uma armadilha para uma casa válida do campo; cada casa aceita apenas 1 armadilha. Quando o gatilho dela acontecer, clique na armadilha pronta para ativá-la. Para usar um item, arraste-o sobre uma tropa aliada que tenha inteligência e espaço suficientes. Você pode usar até 3 itens por turno, e itens equipados podem liberar ataques ou efeitos no menu da tropa." },
    { titulo: "INFORMAÇÕES DA PARTIDA", texto: "Use HISTÓRICO para rever ações recentes e CEMITÉRIO para ver as tropas derrotadas. Você pode abrir este tutorial novamente a qualquer momento pelo botão TUTORIAL ou com F1." }
];
abrir_livro_pendente = variable_global_exists("abrir_livro_menu") && global.abrir_livro_menu;
if (variable_global_exists("abrir_tutorial_menu") && global.abrir_tutorial_menu) {
    ui_modal.tutorial_ativo = true;
    global.abrir_tutorial_menu = false;
}
if (abrir_livro_pendente) global.abrir_livro_menu = false;
#endregion

#region Anúncio de terreno (nome grande na tela)
terreno_anuncio_texto = "";
terreno_anuncio_timer = 0;
terreno_anuncio_duracao = 100; // ~1.6s a 60fps: fade in, hold, fade out
#endregion

#region Animação de bênção e maldição
ritual_texto = "";
ritual_tipo = "";
ritual_timer = 0;
ritual_duracao = 180; // cerca de 3 segundos a 60 FPS
ritual_som = -1;
ritual_fade_final_iniciado = false;
#endregion

// Componentes independentes do controlador. Novos sistemas devem guardar seu
// estado dentro dessas estruturas em vez de acrescentar mais flags soltas aqui.
apresentacao_inicializar(id);

previa_visual_carta = noone;
previa_visual_progresso = 0;

marcas_mesa = [];
rastros_pagamento = [];
online_acao_pagamento = noone;

dano_castelo_pausa_final = 0;

ligacoes_visuais = [];

audio_painel_anterior="";
audio_submenu_anterior="";
audio_historico_pagina=0;

nevoa_dono="";
nevoa_turno_sorteado="";
nevoa_dono_anunciado="";
