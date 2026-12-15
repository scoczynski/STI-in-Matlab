function varargout = STI_App(arquivoInicial, idioma)
%STI_APP  Interface gráfica – STI pela IEC 60268-16:2020 (método indireto)
%         Graphical interface – STI per IEC 60268-16:2020 (indirect method)
%
%   STI_App                      abre a interface / opens the interface
%   STI_App('arquivo.ita')       abre já com a RI carregada / opens with the IR loaded
%   STI_App([], 'en')            interface em inglês / interface in English
%   STI_App('arquivo.ita', 'pt') RI carregada, interface em português
%   fig = STI_App(...)           devolve a figura; fig.UserData tem funções para
%                                automação (carregar, definirJanela,
%                                definirNiveis, calcular, resultado, exportar,
%                                exportarHistorico, definirIdioma, idioma)
%
%   Idioma / Language: escolha 'Português' ou 'English' no menu ao lado do
%   botão Calcular STI. A escolha é lembrada na próxima vez que o app abrir.
%   Pick 'Português' or 'English' in the menu next to the Calculate STI
%   button. The choice is remembered the next time the app opens.
%
%   Passos:
%     1) carregar a resposta ao impulso (.ita, .wav ou .flac)
%     2) conferir a janela de análise (a RI é usada como foi adquirida, a
%        partir de t = 0; duração >= 1,6 s e >= T/2)
%     3) digitar, colar ou importar os níveis medidos por banda de oitava:
%        SINAL + RUÍDO e RUÍDO DE FUNDO (Leq, dB SPL)
%     4) Calcular STI
%   Cada cálculo é acrescentado ao Histórico (exportável para Excel).
%
%   Requer sti_iec60268_16.m e ler_resposta_impulso.m na mesma pasta.
%   Nenhuma toolbox é necessária.

% Copyright (C) 2026 Rodrigo Scoczynski Ribeiro, Giulia Fratoni, Virginia Tardini
% SPDX-License-Identifier: GPL-3.0-only
%
% This file is part of "STI – IEC 60268-16:2020 for MATLAB".
%
% This program is free software: you can redistribute it and/or modify it
% under the terms of the GNU General Public License version 3 as published
% by the Free Software Foundation.
%
% This program is distributed in the hope that it will be useful, but
% WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY
% or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License
% for more details.
%
% You should have received a copy of the GNU General Public License along
% with this program. If not, see <https://www.gnu.org/licenses/>.

pastaApp = fileparts(mfilename('fullpath'));
if exist('sti_iec60268_16', 'file') ~= 2 || exist('ler_resposta_impulso', 'file') ~= 2
    addpath(pastaApp);
end
if nargin < 1, arquivoInicial = []; end
if nargin < 2 || isempty(idioma)
    try
        idioma = getpref('STI_App', 'idioma', 'pt');
    catch
        idioma = 'pt';
    end
end
idioma = validarIdioma(idioma);
tx     = dicionario(idioma);

%% ------------------------- estado -------------------------------------
fcNom     = [125 250 500 1000 2000 4000 8000];
S         = struct('h', [], 'fs', [], 'arquivo', '', 'R', []);
historico = table();
azul      = [0.16 0.44 0.75];
cinza     = [0.35 0.35 0.35];

%% ------------------------- janela principal ---------------------------
% Os textos são definidos em aplicarIdioma(), a partir do dicionário.
fig = uifigure('Position', [60 60 1380 840]);
gPrin = uigridlayout(fig, [1 2], 'ColumnWidth', {460, '1x'}, ...
    'Padding', [8 8 8 8], 'ColumnSpacing', 10);

%% ===================== coluna esquerda: entradas =======================
gEsq = uigridlayout(gPrin, [5 1], 'RowHeight', {124, 178, '1x', 86, 46}, ...
    'Padding', [0 0 0 0], 'RowSpacing', 8);

% ---- 1) resposta ao impulso
p1 = uipanel(gEsq, 'FontWeight', 'bold');
g1 = uigridlayout(p1, [3 2], 'ColumnWidth', {120, '1x'}, 'RowHeight', {28, 24, 22});
btnCarregar = uibutton(g1, 'ButtonPushedFcn', @(~, ~) cbCarregar());
btnCarregar.Layout.Row = 1; btnCarregar.Layout.Column = 1;
lblArq = uilabel(g1, 'Text', '', 'FontWeight', 'bold');
lblArq.Layout.Row = 1; lblArq.Layout.Column = 2;
lblCanal = uilabel(g1, 'HorizontalAlignment', 'right');
lblCanal.Layout.Row = 2; lblCanal.Layout.Column = 1;
ddCanal = uidropdown(g1, 'Items', {'1'}, 'Enable', 'off', ...
    'ValueChangedFcn', @(~, ~) cbMudouCanal());
ddCanal.Layout.Row = 2; ddCanal.Layout.Column = 2;
lblInfo = uilabel(g1, 'Text', '', 'FontColor', cinza);
lblInfo.Layout.Row = 3; lblInfo.Layout.Column = [1 2];

% ---- 2) janela de análise
p2 = uipanel(gEsq, 'FontWeight', 'bold');
g2 = uigridlayout(p2, [3 4], 'ColumnWidth', {65, '1x', 65, '1x'}, 'RowHeight', {26, 28, '1x'});
lblIni = uilabel(g2, 'HorizontalAlignment', 'right');
lblIni.Layout.Row = 1; lblIni.Layout.Column = 1;
edIni = uieditfield(g2, 'numeric', 'Limits', [0 Inf], 'Value', 0, ...
    'ValueDisplayFormat', '%.4f', 'ValueChangedFcn', @(~, ~) cbJanela());
edIni.Layout.Row = 1; edIni.Layout.Column = 2;
lblFim = uilabel(g2, 'HorizontalAlignment', 'right');
lblFim.Layout.Row = 1; lblFim.Layout.Column = 3;
edFim = uieditfield(g2, 'numeric', 'Limits', [0 Inf], 'Value', 3, ...
    'ValueDisplayFormat', '%.3f', 'ValueChangedFcn', @(~, ~) cbJanela());
edFim.Layout.Row = 1; edFim.Layout.Column = 4;
btnJanelaPadrao = uibutton(g2, 'ButtonPushedFcn', @(~, ~) cbJanelaPadrao());
btnJanelaPadrao.Layout.Row = 2; btnJanelaPadrao.Layout.Column = [1 4];
lblNotaJanela = uilabel(g2, 'WordWrap', 'on', 'FontSize', 11, 'FontColor', cinza);
lblNotaJanela.Layout.Row = 3; lblNotaJanela.Layout.Column = [1 4];

% ---- 3) níveis
p3 = uipanel(gEsq, 'FontWeight', 'bold');
g3 = uigridlayout(p3, [3 3], 'RowHeight', {'1x', 28, 34});
tbNiveis = uitable(g3, 'Data', [fcNom(:) nan(7, 2)], ...
    'ColumnEditable', [false true true], 'RowName', {}, ...
    'ColumnFormat', {'numeric', 'bank', 'bank'}, 'ColumnWidth', {82, 170, 170}, ...
    'CellEditCallback', @(src, ev) cbEditouNivel(src, ev));
tbNiveis.Layout.Row = 1; tbNiveis.Layout.Column = [1 3];
btnImportar = uibutton(g3, 'ButtonPushedFcn', @(~, ~) cbImportar());
btnImportar.Layout.Row = 2; btnImportar.Layout.Column = 1;
btnColar = uibutton(g3, 'ButtonPushedFcn', @(~, ~) cbColar());
btnColar.Layout.Row = 2; btnColar.Layout.Column = 2;
btnLimpar = uibutton(g3, 'ButtonPushedFcn', @(~, ~) cbLimparNiveis());
btnLimpar.Layout.Row = 2; btnLimpar.Layout.Column = 3;
lblNotaNiveis = uilabel(g3, 'WordWrap', 'on', 'FontSize', 11, 'FontColor', cinza);
lblNotaNiveis.Layout.Row = 3; lblNotaNiveis.Layout.Column = [1 3];

% ---- 4) opções
p4 = uipanel(gEsq, 'FontWeight', 'bold');
g4 = uigridlayout(p4, [2 1], 'RowHeight', {22, 22});
chkAud = uicheckbox(g4, 'Value', true);
chkRI  = uicheckbox(g4, 'Value', false);

% ---- calcular, método e idioma
g5 = uigridlayout(gEsq, [1 3], 'ColumnWidth', {'1x', 100, 112}, 'Padding', [0 0 0 0]);
btnCalcular = uibutton(g5, 'FontSize', 16, 'FontWeight', 'bold', ...
    'BackgroundColor', azul, 'FontColor', [1 1 1], 'ButtonPushedFcn', @(~, ~) cbCalcular());
btnMetodo = uibutton(g5, 'ButtonPushedFcn', @(~, ~) cbMetodo());
ddIdioma = uidropdown(g5, 'Items', {'Português', 'English'}, 'ItemsData', {'pt', 'en'}, ...
    'Value', idioma, 'Tooltip', 'Idioma / Language', ...
    'ValueChangedFcn', @(~, ~) cbIdioma());

%% ===================== coluna direita: resultados ======================
gDir = uigridlayout(gPrin, [3 1], 'RowHeight', {104, '1x', 175}, ...
    'Padding', [0 0 0 0], 'RowSpacing', 8);

pRes = uipanel(gDir, 'FontWeight', 'bold');
gRes = uigridlayout(pRes, [3 4], 'ColumnWidth', {200, '1x', 235, 160}, ...
    'RowHeight', {'1x', '1x', '1x'}, 'RowSpacing', 2, 'Padding', [10 4 10 4]);
lblSTI = uilabel(gRes, 'Text', 'STI = –', 'FontSize', 32, 'FontWeight', 'bold');
lblSTI.Layout.Row = [1 3]; lblSTI.Layout.Column = 1;
lblClasse = uilabel(gRes, 'FontSize', 15);
lblClasse.Layout.Row = 1; lblClasse.Layout.Column = 2;
lblNaoCumpridos = uilabel(gRes, 'Text', '', 'FontSize', 12, 'FontWeight', 'bold', ...
    'FontColor', [0.75 0.1 0.1]);
lblNaoCumpridos.Layout.Row = 2; lblNaoCumpridos.Layout.Column = 2;
lblSala = uilabel(gRes, 'FontSize', 13, 'FontColor', cinza);
lblSala.Layout.Row = 3; lblSala.Layout.Column = 2;
lblArqRes = uilabel(gRes, 'Text', '', 'FontColor', cinza, 'WordWrap', 'on');
lblArqRes.Layout.Row = [1 3]; lblArqRes.Layout.Column = 3;
gBtnRes = uigridlayout(gRes, [2 1], 'Padding', [0 2 0 2], 'RowSpacing', 6);
gBtnRes.Layout.Row = [1 3]; gBtnRes.Layout.Column = 4;
btnExp = uibutton(gBtnRes, 'Enable', 'off', 'ButtonPushedFcn', @(~, ~) cbExportar());
btnFig = uibutton(gBtnRes, 'Enable', 'off', 'ButtonPushedFcn', @(~, ~) cbSalvarGraficos());

tg = uitabgroup(gDir);
tabRI     = uitab(tg);
tabMTF    = uitab(tg);
tabMTI    = uitab(tg);
tabBandas = uitab(tg);
tabMat    = uitab(tg);
tabHist   = uitab(tg);
axRI  = uiaxes(uigridlayout(tabRI,  [1 1]));
axMTF = uiaxes(uigridlayout(tabMTF, [1 1]));
axMTI = uiaxes(uigridlayout(tabMTI, [1 1]));
tbBandas = uitable(uigridlayout(tabBandas, [1 1]), 'RowName', {});
tbMat    = uitable(uigridlayout(tabMat,    [1 1]));
gH = uigridlayout(tabHist, [2 3], 'RowHeight', {'1x', 30}, 'ColumnWidth', {'1x', 170, 150});
tbHist = uitable(gH, 'RowName', {});
tbHist.Layout.Row = 1; tbHist.Layout.Column = [1 3];
lblHist = uilabel(gH, 'FontColor', cinza);
lblHist.Layout.Row = 2; lblHist.Layout.Column = 1;
btnExpHist = uibutton(gH, 'ButtonPushedFcn', @(~, ~) cbExportarHistorico());
btnExpHist.Layout.Row = 2; btnExpHist.Layout.Column = 2;
btnLimparHist = uibutton(gH, 'ButtonPushedFcn', @(~, ~) cbLimparHistorico());
btnLimparHist.Layout.Row = 2; btnLimparHist.Layout.Column = 3;

pVer = uipanel(gDir, 'FontWeight', 'bold');
taVer = uitextarea(uigridlayout(pVer, [1 1]), 'Editable', 'off');

aplicarIdioma();

%% ------------------------- API e arquivo inicial ----------------------
fig.UserData = struct( ...
    'carregar',          @carregar, ...
    'definirJanela',     @definirJanela, ...
    'definirNiveis',     @definirNiveis, ...
    'calcular',          @apiCalcular, ...
    'resultado',         @apiResultado, ...
    'exportar',          @apiExportar, ...
    'exportarHistorico', @apiExportarHistorico, ...
    'definirIdioma',     @definirIdioma, ...
    'idioma',            @apiIdioma);

if ~isempty(arquivoInicial)
    carregar(arquivoInicial);
end
if nargout > 0
    varargout{1} = fig;
end


%% =======================================================================
%% Callbacks e funções aninhadas (compartilham o estado)
%% =======================================================================

    function c = canal()
        c = str2double(ddCanal.Value);
    end

    % ---- API (automação/testes): funções aninhadas leem o estado atual
    function apiCalcular()
        calcular(false);
    end

    function R = apiResultado()
        R = S.R;
    end

    function apiExportar(arq)
        exportarResultado(S.R, arq, tx, idioma);
    end

    function apiExportarHistorico(arq)
        writetable(historicoRotulado(), arq, 'WriteMode', 'replacefile');
    end

    function i = apiIdioma()
        i = idioma;
    end

    % ---- idioma
    function cbIdioma()
        definirIdioma(ddIdioma.Value);
        try
            setpref('STI_App', 'idioma', idioma);    % lembrado na próxima abertura
        catch
        end
    end

    function definirIdioma(novo)
        idioma = validarIdioma(novo);
        ddIdioma.Value = idioma;
        aplicarIdioma();
    end

    function aplicarIdioma()
        tx = dicionario(idioma);
        fig.Name = tx.titulo;

        p1.Title = tx.p1;
        btnCarregar.Text = tx.carregarRI;
        lblCanal.Text = tx.canal;
        atualizarInfoArquivo();

        p2.Title = tx.p2;
        lblIni.Text = tx.inicio;
        lblFim.Text = tx.fim;
        btnJanelaPadrao.Text = tx.janelaPadrao;
        lblNotaJanela.Text = tx.notaJanela;

        p3.Title = tx.p3;
        tbNiveis.ColumnName = tx.colNiveis;
        btnImportar.Text = tx.importar;   btnImportar.Tooltip = tx.dicaImportar;
        btnColar.Text = tx.colar;         btnColar.Tooltip = tx.dicaColar;
        btnLimpar.Text = tx.limpar;
        lblNotaNiveis.Text = tx.notaNiveis;

        p4.Title = tx.p4;
        chkAud.Text = tx.chkAud;
        chkRI.Text = tx.chkRI;

        btnCalcular.Text = tx.calcular;
        btnMetodo.Text = tx.metodo;

        pRes.Title = tx.pRes;
        btnExp.Text = tx.exportar;
        btnFig.Text = tx.salvarGraficos;

        tabRI.Title = tx.abas{1};  tabMTF.Title = tx.abas{2};  tabMTI.Title = tx.abas{3};
        tabBandas.Title = tx.abas{4};  tabMat.Title = tx.abas{5};  tabHist.Title = tx.abas{6};
        lblHist.Text = tx.notaHist;
        btnExpHist.Text = tx.exportarHist;
        btnLimparHist.Text = tx.limparHist;
        tbHist.Data = historicoRotulado();

        pVer.Title = tx.pVer;

        if isempty(S.R)
            limparResultado();
        else
            mostrarResultado(S.R);       % refaz rótulos, gráficos e verificações
        end
    end

    function atualizarInfoArquivo()
        if isempty(S.h)
            lblArq.Text = tx.nenhumArquivo;
            lblArq.Tooltip = '';
            lblInfo.Text = '';
        else
            [~, nome, ext] = fileparts(S.arquivo);
            lblArq.Text = [nome ext];
            lblArq.Tooltip = S.arquivo;
            lblInfo.Text = sprintf(tx.infoArquivo, S.fs, size(S.h, 1)/S.fs, size(S.h, 2));
        end
    end

    % ---- 1) resposta ao impulso
    function cbCarregar()
        [f, pth] = uigetfile(tx.filtroRI, tx.selecioneRI);
        figure(fig);
        if isequal(f, 0), return; end
        carregar(fullfile(pth, f));
    end

    function carregar(arq)
        arq = char(arq);
        dlg = uiprogressdlg(fig, 'Title', tx.carregando, 'Message', arq, 'Indeterminate', 'on');
        try
            [x, fs] = ler_resposta_impulso(arq, idioma);
        catch ME
            close(dlg);
            uialert(fig, ME.message, tx.erroLer);
            return
        end
        close(dlg);
        S.h = x;  S.fs = fs;  S.arquivo = arq;
        nCh = size(x, 2);
        ddCanal.Items  = compose('%d', 1:nCh);
        ddCanal.Value  = '1';
        ddCanal.Enable = nCh > 1;
        atualizarInfoArquivo();
        limparResultado();
        cbJanelaPadrao();
        tg.SelectedTab = tabRI;
    end

    function cbMudouCanal()
        limparResultado();
    end

    % ---- 2) janela
    function cbJanelaPadrao()
        if isempty(S.h)
            definirJanela(0, 3);
        else
            definirJanela(0, min(3, size(S.h, 1)/S.fs));
        end
    end

    function definirJanela(t0, t1)
        edIni.Value = t0;
        edFim.Value = t1;
        cbJanela();
    end

    function cbJanela()
        if ~isempty(S.h)
            duracaoRI = size(S.h, 1)/S.fs;
            if edFim.Value > duracaoRI, edFim.Value = duracaoRI; end
        end
        if edFim.Value <= edIni.Value
            uialert(fig, tx.janelaInvalidaMsg, tx.janelaInvalida);
        end
        plotarRI();
    end

    % ---- 3) níveis
    function cbEditouNivel(src, ev)
        v = ev.NewData;
        if ~isnan(v) && (v < -20 || v > 160)
            src.Data(ev.Indices(1), ev.Indices(2)) = ev.PreviousData;
            uialert(fig, tx.nivelForaMsg, tx.valorInvalido);
        end
    end

    function definirNiveis(LsN, Ln)
        tbNiveis.Data = [fcNom(:) double(LsN(:)) double(Ln(:))];
    end

    function cbLimparNiveis()
        tbNiveis.Data = [fcNom(:) nan(7, 2)];
    end

    function cbImportar()
        [f, pth] = uigetfile(tx.filtroNiveis, tx.importarNiveis);
        figure(fig);
        if isequal(f, 0), return; end
        arq = fullfile(pth, f);
        try
            [~, ~, ext] = fileparts(arq);
            if any(strcmpi(ext, {'.xlsx', '.xls'}))
                M = readmatrix(arq);
            else
                M = textoParaMatriz(fileread(arq));
            end
            tbNiveis.Data(:, 2:3) = formatarNiveis(M, tx);
        catch ME
            uialert(fig, ME.message, tx.erroImportar);
        end
    end

    function cbColar()
        try
            conteudo = clipboard('paste');
        catch
            conteudo = '';
        end
        if isempty(strtrim(conteudo))
            uialert(fig, tx.areaVazia, tx.colarTitulo);
            return
        end
        try
            tbNiveis.Data(:, 2:3) = formatarNiveis(textoParaMatriz(conteudo), tx);
        catch ME
            uialert(fig, ME.message, tx.erroColar);
        end
    end

    % ---- cálculo
    function cbCalcular()
        calcular(true);
    end

    function calcular(comDialogos)
        if isempty(S.h)
            avisar(tx.faltaRIMsg, tx.faltaRI, comDialogos);
            return
        end
        if edFim.Value <= edIni.Value
            avisar(tx.janelaInvalidaMsg, tx.janelaInvalida, comDialogos);
            return
        end
        N = tbNiveis.Data(:, 2:3);
        vazio = all(isnan(N(:)));
        if ~vazio && any(isnan(N(:)))
            avisar(tx.niveisIncompletosMsg, tx.niveisIncompletos, comDialogos);
            return
        end
        dlg = [];
        if comDialogos
            dlg = uiprogressdlg(fig, 'Title', tx.calculando, 'Indeterminate', 'on', ...
                'Message', tx.calculandoMsg);
        end
        try
            entrada = struct('h', S.h(:, canal()), 'fs', S.fs, 'nome', S.arquivo);
            comum = {'janela', [edIni.Value edFim.Value], ...
                     'compensarRuidoRI', chkRI.Value, 'verbose', false, 'idioma', idioma};
            if vazio
                [~, R] = sti_iec60268_16(entrada, [], [], comum{:});
            else
                [~, R] = sti_iec60268_16(entrada, N(:, 1).', N(:, 2).', comum{:}, ...
                    'sinalIncluiRuido', true, 'efeitosAuditivos', chkAud.Value);
            end
            R.canal = canal();
            R.dataCalculo = datetime('now');
        catch ME
            if ~isempty(dlg), close(dlg); end
            avisar(ME.message, tx.erroCalculo, comDialogos);
            return
        end
        if ~isempty(dlg), close(dlg); end
        S.R = R;
        mostrarResultado(R);
        adicionarHistorico(R);
    end

    function avisar(mensagem, titulo, comDialogos)
        if comDialogos
            uialert(fig, mensagem, titulo);
        else
            error('STI_App:aviso', '%s: %s', titulo, mensagem);
        end
    end

    % ---- exibição
    function mostrarResultado(R)
        verif  = verificacoesNoIdioma(R, idioma);
        nErros = sum(startsWith(verif, '✗'));
        lblSTI.Text = sprintf('STI = %.2f', R.STI);
        lblClasse.Text = sprintf(tx.classe, R.classe);
        if nErros > 0
            lblSTI.FontColor = [0.75 0.1 0.1];
            lblNaoCumpridos.Text = sprintf(tx.naoCumpridos, nErros);
        else
            lblSTI.FontColor = [0 0 0];
            lblNaoCumpridos.Text = '';
        end
        lblSala.Text = sprintf(tx.sala, R.STIsemRuido);
        [~, nome, ext] = fileparts(R.origem);
        lblArqRes.Text = {[nome ext], sprintf(tx.arqRes, R.canal, R.janela_s(1), R.janela_s(2))};
        taVer.Value = verif(:);

        plotarRI();
        plotarMTF(R);
        plotarMTI(R);

        D = R.diagnosticoRI;
        if isempty(R.LsMedido), LsN = nan(7, 1); else, LsN = R.LsMedido(:); end
        tbBandas.Data = [fmt(R.fc(:), '%d', tx), fmt(LsN, '%.1f', tx), fmt(R.Ls(:), '%.1f', tx), ...
            fmt(R.Ln(:), '%.1f', tx), fmt(R.SNR(:), '%.1f', tx), fmt(D.rhoRI_dB(:), '%.1f', tx), ...
            fmt(D.T20_s(:), '%.2f', tx), fmt(R.MTI(:), '%.3f', tx)];
        tbBandas.ColumnName = tx.colBandas;
        tbMat.Data = reshape(fmt(R.mFinal(:), '%.3f', tx), size(R.mFinal));
        tbMat.ColumnName = compose('%d Hz', R.fc);
        tbMat.RowName = compose('fm %.2f Hz', R.fm);

        btnExp.Enable = 'on';
        btnFig.Enable = 'on';
    end

    function limparResultado()
        S.R = [];
        lblSTI.Text = 'STI = –';
        lblSTI.FontColor = [0 0 0];
        lblClasse.Text = tx.classeVazia;
        lblNaoCumpridos.Text = '';
        lblSala.Text = tx.salaVazia;
        lblArqRes.Text = '';
        taVer.Value = {tx.dicaInicial};
        tbBandas.Data = [];
        tbBandas.ColumnName = tx.colBandas;
        tbMat.Data = [];
        btnExp.Enable = 'off';
        btnFig.Enable = 'off';
        eixosVazios();
        plotarRI();
    end

    function eixosVazios()
        cla(axMTF); legend(axMTF, 'off');
        title(axMTF, 'MTF'); xlabel(axMTF, tx.eixoFm); ylabel(axMTF, 'm');
        cla(axMTI);
        title(axMTI, tx.tituloMTIvazio); xlabel(axMTI, tx.eixoBanda); ylabel(axMTI, 'MTI');
    end

    function plotarRI()
        cla(axRI); legend(axRI, 'off');
        if isempty(S.h)
            title(axRI, tx.tituloRIvazio);
            xlabel(axRI, tx.eixoTempo); ylabel(axRI, tx.eixoNivelRI);
            return
        end
        h  = S.h(:, canal());
        fs = S.fs;
        tFim = min(numel(h)/fs, max(edFim.Value + 0.5, 1));
        n  = (1:round(tFim*fs)).';
        Lh = 10*log10(h(n).^2 / max(h.^2) + realmin);
        plot(axRI, (n-1)/fs, Lh, 'Color', [0.5 0.5 0.5], 'HandleVisibility', 'off');
        hold(axRI, 'on');
        yl = [-120 5];
        patch(axRI, [edIni.Value edFim.Value edFim.Value edIni.Value], yl([1 1 2 2]), azul, ...
            'FaceAlpha', 0.10, 'EdgeColor', azul, 'DisplayName', tx.legJanela);
        iISO = find(h.^2 >= max(h.^2)*0.01, 1, 'first');
        xline(axRI, (iISO-1)/fs, '--', 'Color', [0.85 0.33 0.10], 'LineWidth', 1.2, ...
            'DisplayName', sprintf(tx.legSomDireto, (iISO-1)/fs));
        hold(axRI, 'off');
        xlim(axRI, [0 tFim]); ylim(axRI, yl); grid(axRI, 'on');
        xlabel(axRI, tx.eixoTempo); ylabel(axRI, tx.eixoNivelRI);
        title(axRI, tx.tituloRI);
        legend(axRI, 'Location', 'northeast');
    end

    function plotarMTF(R)
        cla(axMTF);
        hold(axMTF, 'on');
        cores = lines(7);
        for k = 1:7
            plot(axMTF, R.fm, R.m0(:, k), '--', 'Color', cores(k, :), 'HandleVisibility', 'off');
            plot(axMTF, R.fm, R.mFinal(:, k), '-o', 'Color', cores(k, :), 'MarkerSize', 4, ...
                'MarkerFaceColor', cores(k, :), 'DisplayName', sprintf('%d Hz', R.fc(k)));
        end
        hold(axMTF, 'off');
        axMTF.XScale = 'log';
        axMTF.XTick = [0.63 1 1.6 2.5 4 6.3 10 12.5];
        xlim(axMTF, [0.6 13.5]); ylim(axMTF, [0 1.05]); grid(axMTF, 'on');
        xlabel(axMTF, tx.eixoFm); ylabel(axMTF, 'm(f_m)');
        title(axMTF, tx.tituloMTF);
        legend(axMTF, 'Location', 'eastoutside');
    end

    function plotarMTI(R)
        cla(axMTI);
        bar(axMTI, 1:7, R.MTI, 'FaceColor', azul);
        text(axMTI, 1:7, R.MTI + 0.03, compose('%.2f', R.MTI), 'HorizontalAlignment', 'center');
        axMTI.XTick = 1:7;
        axMTI.XTickLabel = string(R.fc);
        xlim(axMTI, [0.4 7.6]); ylim(axMTI, [0 1.1]); grid(axMTI, 'on');
        xlabel(axMTI, tx.eixoBanda); ylabel(axMTI, 'MTI');
        title(axMTI, sprintf(tx.tituloMTI, R.STI, R.classe));
    end

    % ---- histórico (guardado com nomes internos; rótulos no idioma atual)
    function adicionarHistorico(R)
        [~, nome, ext] = fileparts(R.origem);
        if isempty(R.LsMedido), LsN = nan(1, 7); else, LsN = R.LsMedido; end
        nAv = sum(startsWith(R.verificacoes, {'✗', '⚠'}));
        linha = table(string([nome ext]), R.canal, R.janela_s(1), R.janela_s(2), ...
            round(R.STI, 3), string(R.classe), round(R.STIsemRuido, 3), nAv, R.dataCalculo, ...
            'VariableNames', {'Arquivo', 'Canal', 'Inicio_s', 'Fim_s', 'STI', 'Classe', ...
                              'STI_semRuido', 'Avisos', 'Data'});
        linha = [linha, ...
            array2table(round(R.MTI, 3), 'VariableNames', compose('MTI_%d', R.fc)), ...
            array2table(LsN,             'VariableNames', compose('SN_%d',  R.fc)), ...
            array2table(R.Ln,            'VariableNames', compose('N_%d',   R.fc))];
        historico = [historico; linha];
        tbHist.Data = historicoRotulado();
    end

    function Th = historicoRotulado()
        Th = historico;
        if isempty(Th), return; end
        Th.Data.Format = tx.formatoData;
        Th.Properties.VariableNames(1:9) = tx.colHist;
    end

    % ---- exportação
    function cbExportar()
        if isempty(S.R), return; end
        [~, nome] = fileparts(S.R.origem);
        [f, pth] = uiputfile('*.xlsx', tx.exportarTitulo, [nome '_STI.xlsx']);
        figure(fig);
        if isequal(f, 0), return; end
        try
            exportarResultado(S.R, fullfile(pth, f), tx, idioma);
            uialert(fig, sprintf(tx.salvoEm, fullfile(pth, f)), tx.exportado, 'Icon', 'success');
        catch ME
            uialert(fig, ME.message, tx.erroExportar);
        end
    end

    function cbSalvarGraficos()
        if isempty(S.R), return; end
        [~, nome] = fileparts(S.R.origem);
        [f, pth] = uiputfile('*.png', tx.salvarGraficosTitulo, [nome '_STI.png']);
        figure(fig);
        if isequal(f, 0), return; end
        [~, base] = fileparts(f);
        try
            exportgraphics(axMTF, fullfile(pth, [base '_MTF.png']), 'Resolution', 200);
            exportgraphics(axMTI, fullfile(pth, [base '_MTI.png']), 'Resolution', 200);
            exportgraphics(axRI,  fullfile(pth, [base tx.sufixoRI '.png']), 'Resolution', 200);
            uialert(fig, sprintf(tx.graficosSalvosMsg, pth, base), tx.graficosSalvos, 'Icon', 'success');
        catch ME
            uialert(fig, ME.message, tx.erroGraficos);
        end
    end

    function cbExportarHistorico()
        if isempty(historico)
            uialert(fig, tx.histVazioMsg, tx.abas{6}); return
        end
        [f, pth] = uiputfile('*.xlsx', tx.exportarHistTitulo, tx.arquivoHist);
        figure(fig);
        if isequal(f, 0), return; end
        try
            writetable(historicoRotulado(), fullfile(pth, f), 'WriteMode', 'replacefile');
            uialert(fig, sprintf(tx.histSalvoMsg, fullfile(pth, f)), tx.exportado, 'Icon', 'success');
        catch ME
            uialert(fig, ME.message, tx.erroExportar);
        end
    end

    function cbLimparHistorico()
        if isempty(historico), return; end
        r = uiconfirm(fig, tx.apagarHistMsg, tx.limparHist, ...
            'Options', {tx.apagar, tx.cancelar}, 'DefaultOption', 2, 'CancelOption', 2);
        if strcmp(r, tx.apagar)
            historico = table();
            tbHist.Data = historico;
        end
    end

    function cbMetodo()
        uialert(fig, tx.metodoTexto, tx.metodoTitulo, 'Icon', 'info');
    end
end


%% =======================================================================
%% Funções auxiliares (sem estado)
%% =======================================================================

function idioma = validarIdioma(idioma)
idioma = lower(strtrim(char(idioma)));
if ~any(strcmp(idioma, {'pt', 'en'}))
    error('STI_App:idioma', 'Idioma inválido / invalid language: use ''pt'' ou/or ''en''.');
end
end

function v = verificacoesNoIdioma(R, idioma)
if isfield(R, 'verificacoesIdiomas')
    v = R.verificacoesIdiomas.(idioma);
else
    v = R.verificacoes;
end
v = v(:);
end

function M = textoParaMatriz(conteudo)
% Converte texto colado/CSV em matriz numérica. Aceita tabulação, ';' ou
% espaços como separador (vírgula decimal) ou ',' como separador (ponto decimal).
linhas = strtrim(splitlines(string(conteudo)));
linhas(linhas == "") = [];
C = cell(numel(linhas), 1);
for i = 1:numel(linhas)
    s = linhas(i);
    if contains(s, sprintf('\t')) || contains(s, ';')
        tok = strrep(regexp(s, '[\t;]+', 'split'), ',', '.');
    elseif contains(s, ' ')
        tok = strrep(regexp(s, '\s+', 'split'), ',', '.');
    else
        tok = split(s, ',');
    end
    C{i} = str2double(tok(:).');
end
nc = max([cellfun(@numel, C); 0]);
M  = nan(numel(C), nc);
for i = 1:numel(C)
    M(i, 1:numel(C{i})) = C{i};
end
end

function N = formatarNiveis(M, tx)
M = M(~all(isnan(M), 2), :);
M = M(:, ~all(isnan(M), 1));
if size(M, 1) ~= 7 && size(M, 2) == 7
    M = M.';
end
if size(M, 1) ~= 7
    error('STI_App:bandas', tx.erro7Bandas, size(M, 1));
end
if size(M, 2) == 3
    M = M(:, 2:3);                     % 1ª coluna = bandas
end
if size(M, 2) ~= 2 || any(isnan(M(:)))
    error('STI_App:colunas', '%s', tx.erro2Colunas);
end
N = M;
end

function exportarResultado(R, arq, tx, idioma)
if isempty(R)
    error('STI_App:semResultado', '%s', tx.semResultado);
end
D  = R.diagnosticoRI;
op = R.opcoes;
semNiveis = all(isnan(R.Ls));
if isempty(R.LsMedido), LsN = nan(1, 7); else, LsN = R.LsMedido; end
fin = @semInf;                                    % ±Inf -> célula vazia no Excel
simNao = @(tf) string(tx.simNao{2 - logical(tf)});
if isfield(R, 'dataCalculo'), data = R.dataCalculo; else, data = datetime('now'); end
data.Format = tx.formatoData;

valores = ["IEC 60268-16:2020"; string(tx.metodoValor); string(R.origem); ...
           string(R.canal); sprintf('%.4f', R.janela_s(1)); sprintf('%.4f', R.janela_s(2)); ...
           sprintf('%.4f', R.STI); string(R.classe); sprintf('%.4f', R.STIsemRuido); ...
           string(tx.filtragem.(lower(op.filtragem))); string(op.ordemFiltro); simNao(~semNiveis); ...
           simNao(op.efeitosAuditivos && ~semNiveis); simNao(op.compensarRuidoRI); string(data)];
writetable(table(string(tx.itensResumo(:)), valores, 'VariableNames', tx.colResumo), arq, ...
    'Sheet', tx.abasExcel{1}, 'WriteMode', 'replacefile');

Tb = table(R.fc(:), fin(LsN(:)), fin(R.Ls(:)), fin(R.Ln(:)), fin(R.SNR(:)), fin(R.correcaoK(:)), ...
    fin(R.Ltotal(:)), fin(R.La(:)), R.fatorRuido(:), R.fatorAuditivo(:), ...
    fin(D.rhoRI_dB(:)), fin(D.INR_dB(:)), D.T20_s(:), R.MTI(:), ...
    'VariableNames', tx.colBandasExcel);
writetable(Tb, arq, 'Sheet', tx.abasExcel{2});

nomesBandas = compose('f%d_Hz', R.fc);
writetable([table(R.fm, 'VariableNames', {'fm_Hz'}), array2table(R.mFinal, 'VariableNames', nomesBandas)], ...
    arq, 'Sheet', tx.abasExcel{3});
writetable([table(R.fm, 'VariableNames', {'fm_Hz'}), array2table(R.m0, 'VariableNames', nomesBandas)], ...
    arq, 'Sheet', tx.abasExcel{4});
writetable([table(R.fm, 'VariableNames', {'fm_Hz'}), array2table(R.TI, 'VariableNames', nomesBandas)], ...
    arq, 'Sheet', tx.abasExcel{5});
writetable(table(string(verificacoesNoIdioma(R, idioma)), 'VariableNames', {tx.colVerif}), ...
    arq, 'Sheet', tx.abasExcel{6});
end

function x = semInf(x)
x(~isfinite(x)) = NaN;
end

function c = fmt(x, formato, tx)
% Números -> textos para exibição (NaN = '–', -Inf = 'sem sinal')
c = compose(formato, x(:));
c(isnan(x(:)))   = {'–'};
c(x(:) == -Inf)  = {tx.semSinal};
c(x(:) ==  Inf)  = {'∞'};
end


%% =======================================================================
%% Dicionário de textos (português / inglês)
%% =======================================================================

function tx = dicionario(idioma)
en = strcmp(idioma, 'en');
d  = @(pt, eng) escolher(en, pt, eng);

% ---- janela e painéis
tx.titulo        = d('STI – IEC 60268-16:2020 (método indireto)', ...
                     'STI – IEC 60268-16:2020 (indirect method)');
tx.p1            = d('1. Resposta ao impulso', '1. Impulse response');
tx.carregarRI    = d('Carregar RI…', 'Load IR…');
tx.nenhumArquivo = d('Nenhum arquivo (.ita, .wav, .flac)', 'No file (.ita, .wav, .flac)');
tx.canal         = d('Canal:', 'Channel:');
tx.infoArquivo   = d('fs = %g Hz   |   %.2f s   |   %d canal(is)', ...
                     'fs = %g Hz   |   %.2f s   |   %d channel(s)');
tx.p2            = d('2. Janela de análise da RI', '2. IR analysis window');
tx.inicio        = d('Início (s)', 'Start (s)');
tx.fim           = d('Fim (s)', 'End (s)');
tx.janelaPadrao  = d('Janela padrão (0 a 3 s)', 'Default window (0 to 3 s)');
tx.notaJanela    = d(['A RI é usada como foi adquirida, a partir de t = 0, com >= 60 ms antes do ' ...
                      'som direto (filtragem reversa, A.3.2.2). Duração >= 1,6 s e >= T/2 (6.2 b); ' ...
                      'o fim deve excluir produtos de distorção da varredura (6.3).'], ...
                     ['The IR is used as acquired, from t = 0, with >= 60 ms before the direct ' ...
                      'sound (backward filtering, A.3.2.2). Duration >= 1.6 s and >= T/2 (6.2 b); ' ...
                      'the end must exclude sweep distortion products (6.3).']);
tx.p3            = d('3. Níveis medidos por banda de oitava (Leq, dB SPL)', ...
                     '3. Measured octave-band levels (Leq, dB SPL)');
tx.colNiveis     = d({'Banda (Hz)', 'Sinal + ruído (dB)', 'Ruído de fundo (dB)'}, ...
                     {'Band (Hz)', 'Signal + noise (dB)', 'Background noise (dB)'});
tx.importar      = d('Importar…', 'Import…');
tx.dicaImportar  = d(['Excel/CSV/TXT: 7 linhas (125 Hz…8 kHz) x 2 colunas (sinal+ruído, ruído); ' ...
                      '1ª coluna opcional com as bandas'], ...
                     ['Excel/CSV/TXT: 7 rows (125 Hz…8 kHz) x 2 columns (signal+noise, noise); ' ...
                      'optional 1st column with the bands']);
tx.colar         = d('Colar (Excel)', 'Paste (Excel)');
tx.dicaColar     = d('Copie no Excel as 7 linhas x 2 colunas (sinal+ruído, ruído) e clique aqui', ...
                     'Copy the 7 rows x 2 columns (signal+noise, noise) in Excel and click here');
tx.limpar        = d('Limpar', 'Clear');
tx.notaNiveis    = d(['O sinal é obtido por subtração energética: Is = I(S+N) - In (A.2.3). ' ...
                      'Tabela vazia = STI sem ruído e sem efeitos auditivos (A.4.1).'], ...
                     ['The signal is obtained by energetic subtraction: Is = I(S+N) - In (A.2.3). ' ...
                      'Empty table = STI without noise and without auditory effects (A.4.1).']);
tx.p4            = d('4. Opções', '4. Options');
tx.chkAud        = d('Mascaramento auditivo e limiar de recepção (A.4) – níveis em dB SPL', ...
                     'Auditory masking and reception threshold (A.4) – levels in dB SPL');
tx.chkRI         = d('Remover o ruído de medição contido na RI (Anexo M, passo 4)', ...
                     'Remove the measurement noise contained in the IR (Annex M, step 4)');
tx.calcular      = d('Calcular STI', 'Calculate STI');
tx.metodo        = d('Método…', 'Method…');

% ---- resultados
tx.pRes          = d('Resultado', 'Result');
tx.classeVazia   = d('Classe (Anexo F): –', 'Class (Annex F): –');
tx.classe        = d('Classe (Anexo F): %s', 'Class (Annex F): %s');
tx.naoCumpridos  = d('✗ %d requisito(s) da norma não cumprido(s)', ...
                     '✗ %d requirement(s) of the standard not met');
tx.salaVazia     = d('STI só da RI (sem ruído): –', 'STI of the IR only (no noise): –');
tx.sala          = d('STI só da RI (sem ruído): %.2f', 'STI of the IR only (no noise): %.2f');
tx.arqRes        = d('canal %d  |  janela %.3f – %.3f s', 'channel %d  |  window %.3f – %.3f s');
tx.exportar      = d('Exportar resultado…', 'Export result…');
tx.salvarGraficos = d('Salvar gráficos…', 'Save plots…');
tx.abas          = d({'RI e janela', 'MTF', 'MTI por banda', 'Tabela por banda', ...
                      'Matriz MTF (14 × 7)', 'Histórico'}, ...
                     {'IR and window', 'MTF', 'MTI per band', 'Table per band', ...
                      'MTF matrix (14 × 7)', 'History'});
tx.notaHist      = d('Cada cálculo é acrescentado aqui.', 'Each calculation is added here.');
tx.exportarHist  = d('Exportar histórico…', 'Export history…');
tx.limparHist    = d('Limpar histórico', 'Clear history');
tx.pVer          = d(['Verificações da norma e avisos  (✓ cumprido   ✗ não cumprido   ' ...
                      '⚠ atenção   • informação)'], ...
                     ['Compliance checks and warnings  (✓ met   ✗ not met   ' ...
                      '⚠ caution   • information)']);
tx.dicaInicial   = d('Carregue a RI, confira a janela, informe os níveis e clique em Calcular STI.', ...
                     'Load the IR, check the window, enter the levels and click Calculate STI.');
tx.colBandas     = d({'Banda (Hz)', 'S+N (dB)', 'Sinal (dB)', 'Ruído (dB)', 'S/R (dB)', ...
                      'SNR da RI (dB)', 'T20 (s)', 'MTI'}, ...
                     {'Band (Hz)', 'S+N (dB)', 'Signal (dB)', 'Noise (dB)', 'S/N (dB)', ...
                      'IR SNR (dB)', 'T20 (s)', 'MTI'});
tx.semSinal      = d('sem sinal', 'no signal');
tx.colHist       = d({'Arquivo', 'Canal', 'Inicio_s', 'Fim_s', 'STI', 'Classe', ...
                      'STI_semRuido', 'Avisos', 'Data'}, ...
                     {'File', 'Channel', 'Start_s', 'End_s', 'STI', 'Class', ...
                      'STI_noNoise', 'Warnings', 'Date'});
tx.formatoData   = d('dd/MM/yyyy HH:mm:ss', 'yyyy-MM-dd HH:mm:ss');

% ---- gráficos
tx.tituloRIvazio = d('Resposta ao impulso', 'Impulse response');
tx.tituloRI      = d('Resposta ao impulso (banda larga) e janela de análise', ...
                     'Impulse response (broadband) and analysis window');
tx.eixoTempo     = d('Tempo (s)', 'Time (s)');
tx.eixoNivelRI   = d('10 lg(h^2 / h^2_{máx}) (dB)', '10 lg(h^2 / h^2_{max}) (dB)');
tx.legJanela     = d('Janela de análise', 'Analysis window');
tx.legSomDireto  = d('Som direto (ISO 3382-1): %.4f s', 'Direct sound (ISO 3382-1): %.4f s');
tx.eixoFm        = d('Frequência de modulação f_m (Hz)', 'Modulation frequency f_m (Hz)');
tx.tituloMTF     = d('MTF  –  tracejado: só a RI   |   contínuo: com ruído e efeitos auditivos', ...
                     'MTF  –  dashed: IR only   |   solid: with noise and auditory effects');
tx.tituloMTIvazio = d('MTI por banda de oitava', 'MTI per octave band');
tx.eixoBanda     = d('Banda de oitava (Hz)', 'Octave band (Hz)');
tx.tituloMTI     = d('STI = %.2f  (classe %s)', 'STI = %.2f  (class %s)');

% ---- diálogos
tx.filtroRI      = d({'*.ita;*.wav;*.flac', 'Resposta ao impulso (*.ita, *.wav, *.flac)'; ...
                      '*.*', 'Todos os arquivos'}, ...
                     {'*.ita;*.wav;*.flac', 'Impulse response (*.ita, *.wav, *.flac)'; ...
                      '*.*', 'All files'});
tx.selecioneRI   = d('Selecione a resposta ao impulso', 'Select the impulse response');
tx.carregando    = d('Carregando', 'Loading');
tx.erroLer       = d('Erro ao ler a resposta ao impulso', 'Error reading the impulse response');
tx.janelaInvalidaMsg = d('O fim da janela deve ser maior que o início.', ...
                         'The window end must be greater than its start.');
tx.janelaInvalida = d('Janela inválida', 'Invalid window');
tx.nivelForaMsg  = d('Nível fora da faixa plausível (-20 a 160 dB SPL).', ...
                     'Level outside the plausible range (-20 to 160 dB SPL).');
tx.valorInvalido = d('Valor inválido', 'Invalid value');
tx.filtroNiveis  = d({'*.xlsx;*.xls;*.csv;*.txt', 'Planilha ou texto (*.xlsx, *.xls, *.csv, *.txt)'}, ...
                     {'*.xlsx;*.xls;*.csv;*.txt', 'Spreadsheet or text (*.xlsx, *.xls, *.csv, *.txt)'});
tx.importarNiveis = d('Importar níveis', 'Import levels');
tx.erroImportar  = d('Erro ao importar os níveis', 'Error importing the levels');
tx.areaVazia     = d('A área de transferência está vazia.', 'The clipboard is empty.');
tx.colarTitulo   = d('Colar', 'Paste');
tx.erroColar     = d('Erro ao colar os níveis', 'Error pasting the levels');
tx.erro7Bandas   = d('São esperadas 7 bandas (125 Hz a 8 kHz); foram encontradas %d linhas.', ...
                     '7 bands are expected (125 Hz to 8 kHz); %d rows were found.');
tx.erro2Colunas  = d(['São esperadas 2 colunas numéricas: sinal + ruído e ruído de fundo ' ...
                      '(opcionalmente uma 1ª coluna com as bandas).'], ...
                     ['2 numeric columns are expected: signal + noise and background noise ' ...
                      '(optionally a 1st column with the bands).']);
tx.faltaRIMsg    = d('Carregue a resposta ao impulso (passo 1).', 'Load the impulse response (step 1).');
tx.faltaRI       = d('Falta a RI', 'No IR loaded');
tx.niveisIncompletosMsg = d(['Preencha as 7 bandas de sinal + ruído e de ruído de fundo, ou deixe ' ...
                             'a tabela inteira vazia (STI sem ruído).'], ...
                            ['Fill in all 7 bands of signal + noise and of background noise, or ' ...
                             'leave the whole table empty (STI without noise).']);
tx.niveisIncompletos = d('Níveis incompletos', 'Incomplete levels');
tx.calculando    = d('Calculando', 'Calculating');
tx.calculandoMsg = d('Filtragem em bandas de oitava e MTF (equação de Schroeder)…', ...
                     'Octave-band filtering and MTF (Schroeder equation)…');
tx.erroCalculo   = d('Erro no cálculo', 'Calculation error');
tx.exportarTitulo = d('Exportar resultado', 'Export result');
tx.salvoEm       = d('Resultado salvo em:\n%s', 'Result saved to:\n%s');
tx.exportado     = d('Exportado', 'Exported');
tx.erroExportar  = d('Erro ao exportar', 'Export error');
tx.salvarGraficosTitulo = d('Salvar gráficos (prefixo)', 'Save plots (prefix)');
tx.sufixoRI      = d('_RI', '_IR');
tx.graficosSalvosMsg = d('Gráficos salvos em %s\n(%s_MTF.png, _MTI.png, _RI.png)', ...
                         'Plots saved to %s\n(%s_MTF.png, _MTI.png, _IR.png)');
tx.graficosSalvos = d('Gráficos salvos', 'Plots saved');
tx.erroGraficos  = d('Erro ao salvar os gráficos', 'Error saving the plots');
tx.histVazioMsg  = d('O histórico está vazio.', 'The history is empty.');
tx.exportarHistTitulo = d('Exportar histórico', 'Export history');
tx.arquivoHist   = d('STI_historico.xlsx', 'STI_history.xlsx');
tx.histSalvoMsg  = d('Histórico salvo em:\n%s', 'History saved to:\n%s');
tx.apagarHistMsg = d('Apagar todas as linhas do histórico?', 'Delete all rows of the history?');
tx.apagar        = d('Apagar', 'Delete');
tx.cancelar      = d('Cancelar', 'Cancel');

% ---- método
tx.metodoTitulo  = d('Como o STI é calculado', 'How the STI is calculated');
tx.metodoTexto   = d({ ...
    'IEC 60268-16:2020 – método indireto (resposta ao impulso), Full STI.', '', ...
    '1. RI analisada como adquirida (t = 0), duração >= 1,6 s e >= T/2 (6.2 b).', ...
    '2. Filtros de oitava 125 Hz – 8 kHz, Butterworth, -3 dB nas bordas, >= 42 dB na banda adjacente, filtragem reversa (A.3.2.2).', ...
    '3. MTF pela equação de Schroeder, 14 frequências de modulação 0,63 – 12,5 Hz (6.1).', ...
    '4. Sinal = (S+N) - N por subtração energética; m'' = m·Is/(Is+In) (A.2.3).', ...
    '5. Mascaramento (Tabela A.2, nível total da banda inferior) e limiar de recepção (Tabela A.3): m'''' = m''·I/(I+Iam+Irt), m <= 1 (A.2.4).', ...
    '6. SNReff = 10 lg(m/(1-m)) limitado a ±15 dB; TI = (SNReff+15)/30; MTI = média das 14 fm; STI = Σα·MTI - Σβ·√(MTIk·MTIk+1), pesos masculinos da Tabela A.1 (A.2.1, A.2.2).', ...
    '7. Classe pelas bandas do Anexo F.', '', ...
    'Validado com a Tabela M.2 (STI = 0,509) e o ensaio C.3.3 (validacao_sti_iec60268_16.m).'}, { ...
    'IEC 60268-16:2020 – indirect method (impulse response), Full STI.', '', ...
    '1. IR analysed as acquired (t = 0), duration >= 1.6 s and >= T/2 (6.2 b).', ...
    '2. Octave filters 125 Hz – 8 kHz, Butterworth, -3 dB at the band edges, >= 42 dB at the adjacent band, backward filtering (A.3.2.2).', ...
    '3. MTF from the Schroeder equation, 14 modulation frequencies 0.63 – 12.5 Hz (6.1).', ...
    '4. Signal = (S+N) - N by energetic subtraction; m'' = m·Is/(Is+In) (A.2.3).', ...
    '5. Masking (Table A.2, total level of the band below) and reception threshold (Table A.3): m'''' = m''·I/(I+Iam+Irt), m <= 1 (A.2.4).', ...
    '6. SNReff = 10 lg(m/(1-m)) limited to ±15 dB; TI = (SNReff+15)/30; MTI = mean of the 14 fm; STI = Σα·MTI - Σβ·√(MTIk·MTIk+1), male weights of Table A.1 (A.2.1, A.2.2).', ...
    '7. Class from the bands of Annex F.', '', ...
    'Validated against Table M.2 (STI = 0.509) and the C.3.3 test (validacao_sti_iec60268_16.m).'});

% ---- exportação para Excel
tx.abasExcel     = d({'Resumo', 'Bandas', 'MTF_final', 'MTF_so_RI', 'TI', 'Verificacoes'}, ...
                     {'Summary', 'Bands', 'MTF_final', 'MTF_IR_only', 'TI', 'Checks'});
tx.colResumo     = d({'Item', 'Valor'}, {'Item', 'Value'});
tx.itensResumo   = d({'Norma'; 'Método'; 'Arquivo'; 'Canal'; 'Janela – início (s)'; ...
                      'Janela – fim (s)'; 'STI'; 'Classe (Anexo F)'; 'STI só da RI (sem ruído)'; ...
                      'Filtragem'; 'Ordem do filtro (protótipo Butterworth)'; 'Níveis informados'; ...
                      'Efeitos auditivos (A.4)'; 'Ruído da RI removido (Anexo M, passo 4)'; 'Data'}, ...
                     {'Standard'; 'Method'; 'File'; 'Channel'; 'Window – start (s)'; ...
                      'Window – end (s)'; 'STI'; 'Class (Annex F)'; 'STI of the IR only (no noise)'; ...
                      'Filtering'; 'Filter order (Butterworth prototype)'; 'Levels entered'; ...
                      'Auditory effects (A.4)'; 'IR noise removed (Annex M, step 4)'; 'Date'});
tx.metodoValor   = d('Indireto (resposta ao impulso), Full STI', 'Indirect (impulse response), Full STI');
tx.filtragem     = struct('reversa',  d('reversa (A.3.2.2)', 'backward (A.3.2.2)'), ...
                          'fasezero', d('fase zero (não normativa)', 'zero-phase (non-normative)'));
tx.simNao        = d({'sim', 'não'}, {'yes', 'no'});
tx.colBandasExcel = d({'Banda_Hz', 'SinalMaisRuido_dB', 'Sinal_dB', 'Ruido_dB', 'S_R_dB', ...
                       'CorrecaoK_dB', 'Ltotal_dB', 'La_dB', 'FatorRuido', 'FatorAuditivo', ...
                       'SNR_RI_dB', 'INR_dB', 'T20_s', 'MTI'}, ...
                      {'Band_Hz', 'SignalPlusNoise_dB', 'Signal_dB', 'Noise_dB', 'S_N_dB', ...
                       'CorrectionK_dB', 'Ltotal_dB', 'La_dB', 'NoiseFactor', 'AuditoryFactor', ...
                       'IR_SNR_dB', 'INR_dB', 'T20_s', 'MTI'});
tx.colVerif      = d('Verificacao', 'Check');
tx.semResultado  = d('Não há resultado para exportar.', 'There is no result to export.');
end

function s = escolher(en, pt, eng)
if en, s = eng; else, s = pt; end
end
