function [STI, R] = sti_iec60268_16(entrada, Ls, Ln, varargin)
%STI_IEC60268_16  STI pelo método indireto (resposta ao impulso) – IEC 60268-16:2020
%
%   [STI, R] = sti_iec60268_16(entrada, Ls, Ln)
%   [STI, R] = sti_iec60268_16(entrada, Ls, Ln, 'Opcao', valor, ...)
%
%   Full STI (7 bandas de oitava x 14 frequências de modulação) a partir de
%   uma resposta ao impulso (RI) "sem ruído". O ruído de fundo, o nível do
%   sinal, o mascaramento auditivo e o limiar de recepção são acrescentados
%   por pós-processamento (6.2 j, A.2, A.4 e Anexo M, passos 5 e 6).
%   Interface gráfica: STI_App.
%
%   ENTRADA (uma das opções):
%     - arquivo .ita (ITA-Toolbox), .wav ou .flac
%     - objeto itaAudio
%     - struct com os campos .h (amostras da RI) e .fs (Hz)
%     - matriz MTF 14x7 (linhas = fm, colunas = 125…8000 Hz) já livre de
%       ruído e de efeitos auditivos
%
%   Ls : nível do sinal por banda de oitava (125 250 500 1k 2k 4k 8k Hz),
%        dB SPL, 1x7. Com 'sinalIncluiRuido' = true, Ls é a leitura de
%        SINAL + RUÍDO. [] => sem referência acústica: nenhum ruído e nenhum
%        efeito auditivo (A.4.1).
%   Ln : ruído de fundo (Leq) por banda de oitava, dB SPL, 1x7 (8.9.2).
%        [] => sem ruído de fundo.
%
%   OPÇÕES (nome/valor):
%     'canal'            (1)         canal da RI
%     'janela'           ([])        [t_ini t_fim] em s, contados do início do
%                                    arquivo; t_fim = Inf => até o fim.
%                                    [] => [0 'duracao']. A RI é analisada como
%                                    foi adquirida, a partir de t = 0: na
%                                    filtragem reversa a energia do som direto
%                                    filtrado aparece ANTES dele, então a janela
%                                    deve conter >= ~60 ms antes do som direto
%                                    (verificado automaticamente).
%     'duracao'          (3)         duração da janela padrão (s)
%     'sinalIncluiRuido' (false)     true: Ls é (S+N) e o sinal é obtido por
%                                    subtração energética exata, Is = I(S+N) - In
%                                    (nota da A.2.3: I = Is + In). Banda com
%                                    S+N <= N: Is = 0 (m = 0) e aviso.
%     'efeitosAuditivos' (true)      mascaramento (A.4.2) e limiar de recepção
%                                    (A.4.3); só com níveis em dB SPL (A.4.1)
%     'compensarRuidoRI' (false)     remove da MTF o ruído de medição da própria
%                                    RI (Anexo M, passo 4)
%     'filtragem'        ('reversa') 'reversa': filtro IIR aplicado à RI invertida
%                                    no tempo (A.3.2.2); 'fasezero': alternativa
%                                    NÃO normativa (|H| sem fase)
%     'ordemFiltro'      (8)         ordem do protótipo Butterworth (8 => >= 47 dB
%                                    na fc das bandas adjacentes a fs = 44,1 kHz;
%                                    a norma exige >= 42 dB, A.3.2.2 e C.4.1)
%     'correcaoMaxima'   (Inf)       NÃO normativo: limita a correção da subtração
%                                    (dB); o STI vira limite superior
%     'grafico'          (false)     plota MTF e MTI
%     'verbose'          (true)      imprime tabela e verificações
%     'idioma'           ('pt')      'pt' (português) ou 'en' (inglês): idioma
%                                    das verificações, erros, impressão e gráfico
%
%   SAÍDA:
%     STI : índice de transmissão da fala (0…1)
%     R   : struct com os passos intermediários (m0, m, SNReff, TI, MTI,
%           fatores de correção, níveis, janela, diagnóstico da RI) e
%           R.verificacoes (requisitos da norma: ✓ cumprido, ✗ não cumprido,
%           ⚠ atenção, • informação), no idioma escolhido;
%           R.verificacoesIdiomas.pt / .en traz as mesmas mensagens nos dois
%           idiomas
%
%   Referências (IEC 60268-16:2020):
%     6.1      MTF pela equação de Schroeder
%     6.2      RI >= 1,6 s e >= T/2 (b); SNR >= 20 dB por banda (c); níveis (j)
%     6.3      remover produtos de distorção da RI
%     A.2.1    STI = sum(alfa*MTI) - sum(beta*sqrt(MTI_k*MTI_k+1)); TI; MTI
%     A.2.2    só voz masculina (Tabela A.1)
%     A.2.3    ruído ambiente: m' = m*Is/(Is+In)
%     A.2.4    mascaramento/limiar: m'' = m'*I/(I+Iam+Irt); m > 1 => 1
%     A.3.2.2  filtros IEC 61260-1 classe 1, -3 dB nas bordas, >= 42 dB na
%              banda adjacente, filtragem reversa
%     A.4.2    Tabela A.2 – mascaramento pelo nível TOTAL da banda k-1
%     A.4.3    Tabela A.3 – limiar de recepção (a norma imprime A_k/E; é A_k/10)
%     Anexo C  C.3.3 – ensaio com RI sintética (validacao_sti_iec60268_16)
%     Anexo F  bandas de qualificação (U, J … A, A+)
%     Anexo M  sequência de pós-processamento (exemplo da Tabela M.2)
%
%   Ver também: STI_App, ler_resposta_impulso, validacao_sti_iec60268_16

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

if nargin < 2, Ls = []; end
if nargin < 3, Ln = []; end

%% ------------------------- Opções -------------------------------------
p = inputParser;
p.FunctionName = 'sti_iec60268_16';
addParameter(p, 'canal', 1, @(x) isscalar(x) && x >= 1 && x == round(x));
addParameter(p, 'janela', [], @(x) isempty(x) || (isnumeric(x) && numel(x) == 2));
addParameter(p, 'duracao', 3, @(x) isscalar(x) && x > 0);
addParameter(p, 'sinalIncluiRuido', false, @islogicalish);
addParameter(p, 'efeitosAuditivos', true, @islogicalish);
addParameter(p, 'compensarRuidoRI', false, @islogicalish);
addParameter(p, 'filtragem', 'reversa', @(x) any(strcmpi(x, {'reversa', 'fasezero'})));
addParameter(p, 'ordemFiltro', 8, @(x) isscalar(x) && x >= 2 && x == round(x));
addParameter(p, 'correcaoMaxima', Inf, @(x) isscalar(x) && x > 0);
addParameter(p, 'grafico', false, @islogicalish);
addParameter(p, 'verbose', true, @islogicalish);
addParameter(p, 'idioma', 'pt', @(x) any(strcmpi(x, {'pt', 'en'})));
parse(p, varargin{:});
op = p.Results;
op.idioma = lower(char(op.idioma));
en = strcmp(op.idioma, 'en');

C = constantes();
verif = struct('pt', {{}}, 'en', {{}});          % mensagens nos dois idiomas

%% ------------------------- 1) MTF "sem ruído" --------------------------
if isnumeric(entrada) && isequal(size(entrada), [14 7])
    m0     = double(entrada);
    origem = txt(en, 'matriz MTF 14x7 fornecida', '14x7 MTF matrix supplied');
    D      = struct();
else
    [h, fs, origem] = carregarRI(entrada, op.canal, op.idioma);
    [m0, D] = mtfDaRI(h, fs, C, op);
    verif.pt = [verif.pt, D.verificacoesIdiomas.pt];
    verif.en = [verif.en, D.verificacoesIdiomas.en];
end

%% ------------------------- 2) Níveis (pós-processamento) ---------------
temNiveis = ~isempty(Ls) && ~all(isnan(double(Ls(:))));
temRuido  = ~isempty(Ln) && ~all(isnan(double(Ln(:))));
if ~temNiveis && temRuido
    error('sti_iec60268_16:semLs', txt(en, ...
        'Para considerar o ruído de fundo (Ln) é preciso informar também o nível do sinal (Ls).', ...
        'To account for the background noise (Ln), the signal level (Ls) must also be given.'));
end

LsMedido  = [];
K         = zeros(1, 7);
invalidas = false(1, 7);
incertas  = false(1, 7);
limitadas = false(1, 7);
if temNiveis
    Ls = comoLinha7(Ls, 'Ls', en);
    if temRuido
        Ln = comoLinha7(Ln, 'Ln', en);
    else
        Ln = -Inf(1, 7);
    end
    if any(isnan([Ls Ln]))
        error('sti_iec60268_16:nan', txt(en, ...
            'Há níveis faltando (NaN): informe as 7 bandas.', ...
            'Missing levels (NaN): enter all 7 bands.'));
    end

    if op.sinalIncluiRuido
        if ~temRuido
            error('sti_iec60268_16:semLn', txt(en, ...
                'Com ''sinalIncluiRuido'' é preciso informar o ruído de fundo (Ln).', ...
                'With ''sinalIncluiRuido'' the background noise (Ln) must be given.'));
        end
        LsMedido = Ls;
        dL  = LsMedido - Ln;                            % (S+N) - N, dB
        pos = dL > 0;
        K   = inf(1, 7);
        K(pos)    = -10*log10(1 - 10.^(-dL(pos)/10));   % Is = I(S+N) - In
        invalidas = ~pos;
        incertas  = pos & dL < 3;
        limitadas = K > op.correcaoMaxima;              % opção não normativa
        K(limitadas) = op.correcaoMaxima;
        Ls = LsMedido - K;                              % -Inf => sem sinal
    end

    Is = 10.^(Ls/10);
    In = 10.^(Ln/10);
    I  = Is + In;                                % intensidade total (nota da A.2.3)
    Cn = Is ./ I;                                % A.2.3 / Anexo M passo 5c
    Cn(I == 0) = 0;
    L  = 10*log10(I);                            % Anexo M passo 5e

    La  = nan(1, 7);
    Iam = zeros(1, 7);
    Irt = zeros(1, 7);
    Ca  = ones(1, 7);
    if op.efeitosAuditivos
        for k = 2:7                              % 125 Hz não é mascarada
            La(k)  = mascaramentoLa(L(k-1));     % Tabela A.2 (nível TOTAL k-1)
            Iam(k) = 10^(La(k)/10) * I(k-1);     % A.4.2
        end
        Irt = 10.^(C.Ak/10);                     % A.4.3
        Ca  = I ./ (I + Iam + Irt);              % A.2.4
    end

    % ---- verificações dos níveis
    if op.sinalIncluiRuido
        if any(invalidas)
            b = lista(C.fcNom(invalidas));
            verif = msg(verif, ...
                sprintf(['✗ S+N <= N na(s) banda(s) %s Hz: o sinal não pode ser separado ' ...
                         'do ruído e foi considerado nulo (Is = 0, m = 0).'], b), ...
                sprintf(['✗ S+N <= N in band(s) %s Hz: the signal cannot be separated ' ...
                         'from the noise and was set to zero (Is = 0, m = 0).'], b));
        end
        if any(incertas)
            b = lista(C.fcNom(incertas));
            verif = msg(verif, ...
                sprintf(['⚠ (S+N) - N < 3 dB na(s) banda(s) %s Hz: a subtração do ruído ' ...
                         'é muito sensível ao erro de medição dos níveis.'], b), ...
                sprintf(['⚠ (S+N) - N < 3 dB in band(s) %s Hz: the noise subtraction ' ...
                         'is very sensitive to level measurement errors.'], b));
        end
        if ~any(invalidas | incertas)
            verif = msg(verif, '✓ (S+N) - N >= 3 dB em todas as bandas.', ...
                               '✓ (S+N) - N >= 3 dB in all bands.');
        end
        if any(limitadas)
            b = lista(C.fcNom(limitadas));
            verif = msg(verif, ...
                sprintf(['⚠ NÃO NORMATIVO: correção limitada a %.1f dB em %s Hz; ' ...
                         'o STI é um limite superior.'], op.correcaoMaxima, b), ...
                sprintf(['⚠ NON-NORMATIVE: correction limited to %.1f dB at %s Hz; ' ...
                         'the STI is an upper bound.'], op.correcaoMaxima, b));
        end
    end
    if op.efeitosAuditivos
        verif = msg(verif, ...
            ['• Mascaramento auditivo (A.4.2, Tabela A.2) e limiar de ' ...
             'recepção (A.4.3, Tabela A.3) aplicados.'], ...
            ['• Level-dependent auditory masking (A.4.2, Table A.2) and absolute ' ...
             'speech reception threshold (A.4.3, Table A.3) applied.']);
    else
        verif = msg(verif, ...
            ['⚠ Efeitos auditivos desativados: correto só para níveis sem ' ...
             'referência acústica (A.4.1).'], ...
            ['⚠ Auditory effects disabled: correct only for levels without an ' ...
             'acoustic reference (A.4.1).']);
    end
else
    % Sem referência acústica: sem ruído e sem efeitos auditivos (A.4.1)
    Ls = nan(1, 7); Ln = nan(1, 7); L = nan(1, 7);
    Cn = ones(1, 7); Ca = ones(1, 7);
    La = nan(1, 7); Iam = zeros(1, 7); Irt = zeros(1, 7);
    verif = msg(verif, ...
        '• Sem níveis: STI sem ruído de fundo e sem efeitos auditivos (A.4.1).', ...
        '• No levels: STI without background noise and without auditory effects (A.4.1).');
end

%% ------------------------- 3) MTF corrigida e STI ----------------------
m = m0 .* Cn .* Ca;                                   % 14x7
[STI, MTI, TI, SNReff, mFinal] = stiDaMatriz(m, C);
STIsemRuido = stiDaMatriz(m0, C);                     % só a RI (sala/canal)

%% ------------------------- Saída ---------------------------------------
R = struct();
R.STI             = STI;
R.classe          = classeSTI(STI);
R.STIsemRuido     = STIsemRuido;
R.MTI             = MTI;
R.fc              = C.fcNom;
R.fm              = C.fm(:);
R.m0              = m0;          % MTF da RI (sem ruído/efeitos auditivos)
R.m               = m;           % MTF corrigida, antes de truncar
R.mFinal          = mFinal;      % MTF usada no cálculo (0 <= m <= 1)
R.SNReff          = SNReff;
R.TI              = TI;
R.LsMedido        = LsMedido;    % (S+N), quando 'sinalIncluiRuido'
R.Ls              = Ls;          % sinal usado no cálculo
R.Ln              = Ln;
R.SNR             = Ls - Ln;
R.correcaoK       = K;           % dB subtraídos de (S+N)
R.bandasInvalidas = invalidas;   % S+N <= N
R.bandasIncertas  = incertas;    % 0 < (S+N)-N < 3 dB
R.bandasLimitadas = limitadas;   % só com 'correcaoMaxima' finita
R.limiteSuperior  = any(limitadas);
R.Ltotal          = L;
R.La              = La;
R.Iam             = Iam;
R.Irt             = Irt;
R.fatorRuido      = Cn;          % Is/(Is+In)
R.fatorAuditivo   = Ca;          % I/(I+Iam+Irt)
R.janela_s        = [];
if isfield(D, 'janela_s'), R.janela_s = D.janela_s; end
R.diagnosticoRI   = D;
R.verificacoes    = verif.(op.idioma);
R.verificacoesIdiomas = verif;   % .pt e .en
R.origem          = origem;
R.opcoes          = op;

if op.verbose, imprimir(R, en); end
if op.grafico, plotar(R, en); end
end


%% =======================================================================
%% Funções locais
%% =======================================================================

function C = constantes()
C.fcNom = [125 250 500 1000 2000 4000 8000];               % nominais
C.fc    = 1000 * 10.^((-9:3:9)/10);                        % exatas, IEC 61260-1 (base 10)
C.fm    = [0.63 0.8 1 1.25 1.6 2 2.5 3.15 4 5 6.3 8 10 12.5];   % A.1.4
C.alfa  = [0.085 0.127 0.230 0.233 0.309 0.224 0.173];     % Tabela A.1
C.beta  = [0.085 0.078 0.065 0.011 0.047 0.095];           % Tabela A.1
C.Ak    = [46 27 12 6.5 7.5 8 12];                         % Tabela A.3, dB SPL
end

function tf = islogicalish(x)
tf = isscalar(x) && (islogical(x) || isnumeric(x));
end

function s = txt(en, pt, eng)
% Texto no idioma escolhido
if en, s = eng; else, s = pt; end
end

function v = msg(v, pt, en)
% Acrescenta uma mensagem de verificação nos dois idiomas
v.pt{end+1} = pt;
v.en{end+1} = en;
end

function v = comoLinha7(v, nome, en)
v = double(v(:).');
if numel(v) ~= 7
    error('sti_iec60268_16:tamanho', txt(en, ...
        '%s deve ter 7 valores (bandas de 125 Hz a 8 kHz), recebeu %d.', ...
        '%s must have 7 values (bands from 125 Hz to 8 kHz); got %d.'), nome, numel(v));
end
end

function s = lista(v)
s = strjoin(string(v), ', ');
end

function La = mascaramentoLa(L)
% Tabela A.2 – mascaramento auditivo em função do nível L (dB) da banda k-1
if L < 63
    La = 0.5*L - 65;
elseif L < 67
    La = 1.8*L - 146.9;
elseif L < 100
    La = 0.5*L - 59.8;
else
    La = -10;
end
end

function [STI, MTI, TI, SNReff, mT] = stiDaMatriz(m, C)
mT     = min(max(m, 0), 1);                  % A.2.4: m > 1 => 1
SNReff = 10*log10(mT ./ (1 - mT));           % A.2.1
SNReff = min(max(SNReff, -15), 15);          % limitado a ±15 dB
TI     = (SNReff + 15) / 30;
MTI    = mean(TI, 1);                        % média nas 14 fm
STI    = sum(C.alfa .* MTI) - sum(C.beta .* sqrt(MTI(1:6) .* MTI(2:7)));
STI    = min(max(STI, 0), 1);                % STI > 1 => 1
end

function c = classeSTI(STI)
% Anexo F – bandas nominais de qualificação
limites = [0.36 0.40 0.44 0.48 0.52 0.56 0.60 0.64 0.68 0.72 0.76];
nomes   = {'U','J','I','H','G','F','E','D','C','B','A','A+'};
c = nomes{sum(STI >= limites) + 1};
end

function i0 = inicioRI(h)
% ISO 3382-1: início da RI = 1ª amostra com h² a no máximo 20 dB do pico
e  = h.^2;
i0 = find(e >= max(e) * 10^(-20/10), 1, 'first');
end

% ----------------------------------------------------------------------
function [h, fs, origem] = carregarRI(entrada, canal, idioma)
en = strcmp(idioma, 'en');
if isstruct(entrada) && isfield(entrada, 'h') && isfield(entrada, 'fs')
    x = entrada.h;  fs = entrada.fs;  origem = 'struct (h, fs)';
    if isfield(entrada, 'nome'), origem = char(entrada.nome); end
elseif isa(entrada, 'itaAudio')
    x = entrada(1).timeData;  fs = entrada(1).samplingRate;
    origem = txt(en, 'objeto itaAudio', 'itaAudio object');
elseif ischar(entrada) || isstring(entrada)
    [x, fs] = ler_resposta_impulso(entrada, idioma);
    origem  = char(entrada);
else
    error('sti_iec60268_16:entrada', txt(en, ...
        'Entrada inválida: use arquivo .ita/.wav, itaAudio, struct(h,fs) ou matriz MTF 14x7.', ...
        'Invalid input: use an .ita/.wav file, itaAudio, struct(h,fs) or a 14x7 MTF matrix.'));
end
if isvector(x), x = x(:); end
if canal > size(x, 2)
    error('sti_iec60268_16:canal', txt(en, ...
        'A RI tem %d canal(is); pediu-se o canal %d.', ...
        'The IR has %d channel(s); channel %d was requested.'), size(x, 2), canal);
end
h  = double(x(:, canal));
fs = double(fs);
end

% ----------------------------------------------------------------------
function [m0, D] = mtfDaRI(h, fs, C, op)
en = strcmp(op.idioma, 'en');
v = struct('pt', {{}}, 'en', {{}});
N = numel(h);
iISO = inicioRI(h);

% ---- janela de análise --------------------------------------------------
% A RI é analisada como foi adquirida: a janela começa em t = 0 (instante da
% excitação), mantendo o atraso antes do som direto, e termina antes da cauda
% de ruído / produtos de distorção (6.2 b, 6.3).
if isempty(op.janela)
    i0 = 1;
    i1 = min(N, round(op.duracao*fs));
else
    i0 = max(1, round(op.janela(1)*fs) + 1);
    i1 = min(N, round(op.janela(2)*fs));
end
if i1 - i0 < 10
    error('sti_iec60268_16:janela', txt(en, ...
        'Janela de análise vazia ou inválida.', 'Empty or invalid analysis window.'));
end
hw = h(i0:i1);
Nw = numel(hw);
Tw = Nw / fs;

% ---- atraso antes do som direto (necessário para a filtragem reversa) ----
% Na filtragem reversa a energia do som direto filtrado em cada banda
% aparece ANTES do som direto. A janela precisa conter esse trecho: exige-se
% o tempo em que a resposta do filtro de 125 Hz acumula 99 % da energia.
atraso = (iISO - i0) / fs;
atrasoNec = 0;
if strcmpi(op.filtragem, 'reversa')
    atrasoNec = tempoEnergiaFiltro(fs, C.fc(1), op.ordemFiltro, 0.99);
end
[~, iPico] = max(abs(h));
if i0 > iPico
    v = msg(v, '✗ A janela começa depois do pico da RI: o som direto foi cortado.', ...
               '✗ The window starts after the IR peak: the direct sound was cut off.');
elseif atraso < atrasoNec
    v = msg(v, ...
        sprintf(['✗ Só %.1f ms antes do som direto (ISO 3382-1: %.4f s). Com a filtragem ' ...
            'reversa (A.3.2.2) a energia do som direto filtrado aparece antes dele e é perdida: ' ...
            'comece a janela em t = 0 ou garanta >= %.0f ms antes do som direto.'], ...
            1000*atraso, (iISO-1)/fs, 1000*atrasoNec), ...
        sprintf(['✗ Only %.1f ms before the direct sound (ISO 3382-1: %.4f s). With backward ' ...
            'filtering (A.3.2.2) the energy of the filtered direct sound appears before it and is ' ...
            'lost: start the window at t = 0 or keep >= %.0f ms before the direct sound.'], ...
            1000*atraso, (iISO-1)/fs, 1000*atrasoNec));
elseif strcmpi(op.filtragem, 'reversa')
    v = msg(v, ...
        sprintf(['✓ Trecho antes do som direto: %.1f ms >= %.0f ms (resposta do ' ...
            'filtro de 125 Hz na filtragem reversa).'], 1000*atraso, 1000*atrasoNec), ...
        sprintf(['✓ Segment before the direct sound: %.1f ms >= %.0f ms (response of the ' ...
            '125 Hz filter with backward filtering).'], 1000*atraso, 1000*atrasoNec));
end
if Tw >= 1.6
    v = msg(v, sprintf('✓ Duração da RI analisada: %.2f s >= 1,6 s (6.2 b).', Tw), ...
               sprintf('✓ Analysed IR duration: %.2f s >= 1.6 s (6.2 b).', Tw));
else
    v = msg(v, sprintf('✗ Duração da RI analisada: %.2f s < 1,6 s (6.2 b).', Tw), ...
               sprintf('✗ Analysed IR duration: %.2f s < 1.6 s (6.2 b).', Tw));
end

% ---- filtros de oitava (A.3.2.2) ----------------------------------------
switch lower(op.filtragem)
    case 'reversa'
        Npad = 0;                         % transitório antes do início: descartado
    case 'fasezero'
        Npad = round(0.5*fs);
end
x = [zeros(Npad, 1); hw; zeros(Npad, 1)];
[y, aten] = filtrarOitavas(x, fs, C.fc, op.ordemFiltro, op.filtragem, en);
E = y.^2;                                         % h_k^2(t)

if all(aten >= 42)
    v = msg(v, ...
        sprintf(['✓ Filtros de oitava Butterworth (ordem %d), -3 dB nas bordas; ' ...
            'atenuação mínima na fc da banda adjacente: %.1f dB >= 42 dB (A.3.2.2, C.4.1).'], ...
            op.ordemFiltro, min(aten)), ...
        sprintf(['✓ Butterworth octave filters (order %d), -3 dB at the band edges; ' ...
            'minimum attenuation at the centre frequency of the adjacent band: %.1f dB >= 42 dB ' ...
            '(A.3.2.2, C.4.1).'], op.ordemFiltro, min(aten)));
else
    b = lista(C.fcNom(aten < 42));
    v = msg(v, ...
        sprintf(['✗ Atenuação na fc da banda adjacente < 42 dB em %s Hz ' ...
            '(A.3.2.2, C.4.1): aumente ''ordemFiltro''.'], b), ...
        sprintf(['✗ Attenuation at the centre frequency of the adjacent band < 42 dB at %s Hz ' ...
            '(A.3.2.2, C.4.1): increase ''ordemFiltro''.'], b));
end
if strcmpi(op.filtragem, 'reversa')
    v = msg(v, '✓ Filtragem reversa da RI (A.3.2.2).', ...
               '✓ Backward filtering of the IR (A.3.2.2).');
else
    v = msg(v, '⚠ Filtragem de fase zero: alternativa NÃO normativa à filtragem reversa (A.3.2.2).', ...
               '⚠ Zero-phase filtering: NON-NORMATIVE alternative to backward filtering (A.3.2.2).');
end

% ---- equação de Schroeder (6.1) -----------------------------------------
t   = (0:size(E, 1) - 1).' / fs;
den = sum(E, 1);                                  % ∫ h_k^2 dt
m0  = zeros(numel(C.fm), 7);
for i = 1:numel(C.fm)
    m0(i, :) = abs(exp(-1j*2*pi*C.fm(i)*t).' * E) ./ den;
end

% ---- ruído de medição contido na RI (6.2 c) ------------------------------
nCauda = max(round(0.1*Nw), 1);                   % últimos 10 % da janela
iCauda = Npad + (Nw - nCauda + 1 : Nw);
Pn     = mean(E(iCauda, :), 1);                   % potência do ruído/amostra
Eruido = Pn * Nw;
Esinal = den - Eruido;
rhoRI  = 10*log10(max(Esinal, 0) ./ Eruido);      % "SNR" equivalente da RI
INR    = 10*log10(max(E, [], 1) ./ Pn);           % pico / ruído
if all(rhoRI >= 20)
    v = msg(v, sprintf('✓ SNR da RI >= 20 dB em todas as bandas (6.2 c); mínimo %.1f dB.', min(rhoRI)), ...
               sprintf('✓ IR SNR >= 20 dB in all bands (6.2 c); minimum %.1f dB.', min(rhoRI)));
else
    b = lista(C.fcNom(rhoRI < 20));
    v = msg(v, ...
        sprintf(['✗ SNR da RI < 20 dB em %s Hz (6.2 c): a RI não é "sem ruído" ' ...
            '(considere remover o ruído de medição da RI, Anexo M, passo 4).'], b), ...
        sprintf(['✗ IR SNR < 20 dB at %s Hz (6.2 c): the IR is not "noise-free" ' ...
            '(consider removing the IR measurement noise, Annex M, step 4).'], b));
end

% ---- tempo de reverberação para verificar 6.2 b --------------------------
T20  = estimarT20(E(Npad + (1:Nw), :), fs, Pn);
Tmax = max(T20, [], 'omitnan');
if isempty(Tmax) || isnan(Tmax)
    v = msg(v, '⚠ T20 não estimado: não foi possível verificar a duração >= T/2 (6.2 b).', ...
               '⚠ T20 not estimated: the duration >= T/2 requirement could not be checked (6.2 b).');
elseif Tw >= Tmax/2
    v = msg(v, sprintf('✓ Duração >= T/2: T20 máximo = %.2f s (6.2 b).', Tmax), ...
               sprintf('✓ Duration >= T/2: maximum T20 = %.2f s (6.2 b).', Tmax));
else
    v = msg(v, sprintf('✗ Duração %.2f s < T/2 = %.2f s (6.2 b): aumente a janela.', Tw, Tmax/2), ...
               sprintf('✗ Duration %.2f s < T/2 = %.2f s (6.2 b): extend the window.', Tw, Tmax/2));
end

if op.compensarRuidoRI
    Cc = den ./ Esinal;                           % = 1 + En/Es
    Cc(~isfinite(Cc) | Cc < 1) = 1;
    m0 = m0 .* Cc;
    v = msg(v, '• Ruído de medição da RI removido da MTF (Anexo M, passo 4).', ...
               '• IR measurement noise removed from the MTF (Annex M, step 4).');
end
v = msg(v, ['• Verifique no gráfico da RI se não há produtos de distorção (varredura) ' ...
            'dentro da janela (6.3).'], ...
           ['• Check the IR plot for (sweep) distortion products inside the ' ...
            'window (6.3).']);

D = struct('fs', fs, 'janela_s', [i0-1, i1]/fs, 'duracao_s', Tw, ...
           'inicioISO3382_s', (iISO-1)/fs, ...
           'atrasoAntesSomDireto_s', atraso, 'atrasoNecessario_s', atrasoNec, ...
           'rhoRI_dB', rhoRI, 'INR_dB', INR, 'T20_s', T20, ...
           'atenuacaoAdjacente_dB', aten, ...
           'filtragem', op.filtragem, 'ordemFiltro', op.ordemFiltro, ...
           'ruidoRICompensado', logical(op.compensarRuidoRI), ...
           'verificacoes', {v.(op.idioma)}, 'verificacoesIdiomas', v);
end

% ----------------------------------------------------------------------
function t = tempoEnergiaFiltro(fs, fc, n, fracao)
% Tempo (s) em que a resposta ao impulso do filtro de oitava em fc acumula
% 'fracao' da sua energia.
G = 10^(3/10);
[B, A] = butterPassaBanda(n, fc*G^(-1/2), fc*G^(1/2), fs);
y = [1; zeros(round(0.5*fs) - 1, 1)];
for s = 1:n
    y = filter(B(s, :), A(s, :), y);
end
e = cumsum(y.^2) / sum(y.^2);
t = find(e >= fracao, 1, 'first') / fs;
end

% ----------------------------------------------------------------------
function T = estimarT20(E, fs, Pn)
% T20 por banda (integração de Schroeder com o ruído médio subtraído),
% usado só para verificar a duração mínima da RI (6.2 b).
T = nan(1, size(E, 2));
for k = 1:size(E, 2)
    e   = E(:, k) - Pn(k);
    edc = flipud(cumsum(flipud(e)));
    if edc(1) <= 0, continue; end
    iz = find(edc <= 0, 1, 'first');
    if ~isempty(iz), edc = edc(1:iz-1); end
    Ld  = 10*log10(edc / edc(1));
    i5  = find(Ld <= -5, 1);
    i25 = find(Ld <= -25, 1);
    if isempty(i5) || isempty(i25) || i25 - i5 < 10, continue; end
    tt = (i5:i25).' / fs;
    c  = [tt ones(size(tt))] \ Ld(i5:i25);
    if c(1) < 0, T(k) = -60 / c(1); end
end
end

% ----------------------------------------------------------------------
function [Y, aten] = filtrarOitavas(x, fs, fc, n, modo, en)
% Banco de 7 filtros de oitava Butterworth (protótipo de ordem n), bordas
% fc*G^(±1/2) com G = 10^(3/10) (IEC 61260-1), -3 dB nas bordas.
%   'reversa' : IIR digital (transformação bilinear com pré-distorção das
%               bordas, como butter) aplicado à RI invertida no tempo.
%   'fasezero': |H| do Butterworth analógico aplicado no domínio da frequência.
% aten: atenuação mínima (dB) na fc das bandas adjacentes.
G  = 10^(3/10);
f1 = fc * G^(-1/2);
f2 = fc * G^( 1/2);
if any(f2 >= fs/2)
    error('sti_iec60268_16:fs', txt(en, ...
        'fs = %g Hz: a banda de 8 kHz (até %.0f Hz) exige fs > %.0f Hz.', ...
        'fs = %g Hz: the 8 kHz band (up to %.0f Hz) requires fs > %.0f Hz.'), fs, f2(end), 2*f2(end));
end
N    = numel(x);
Y    = zeros(N, 7);
aten = zeros(1, 7);
switch lower(modo)
    case 'reversa'
        for k = 1:7
            [B, A] = butterPassaBanda(n, f1(k), f2(k), fs);
            yk = flipud(x);
            for s = 1:n
                yk = filter(B(s, :), A(s, :), yk);
            end
            Y(:, k) = flipud(yk);
            aten(k) = atenuacao(n, tan(pi*[fc(k)/G, fc(k)*G]/fs), ...
                                tan(pi*f1(k)/fs), tan(pi*f2(k)/fs), [fc(k)/G, fc(k)*G] < fs/2);
        end
    case 'fasezero'
        Nfft = 2^nextpow2(N);
        X = fft(x, Nfft);
        f = (0:Nfft/2).' * fs / Nfft;
        for k = 1:7
            Om = (f.^2 - f1(k)*f2(k)) ./ (f * (f2(k) - f1(k)));
            H  = 1 ./ sqrt(1 + Om.^(2*n));
            yk = real(ifft(X .* [H; H(end-1:-1:2)]));
            Y(:, k) = yk(1:N);
            aten(k) = atenuacao(n, [fc(k)/G, fc(k)*G], f1(k), f2(k), [fc(k)/G, fc(k)*G] < fs/2);
        end
end
end

function a = atenuacao(n, W, W1, W2, validos)
Om = (W(validos).^2 - W1*W2) ./ (W(validos) * (W2 - W1));
a  = min(10*log10(1 + Om.^(2*n)));
end

% ----------------------------------------------------------------------
function [B, A] = butterPassaBanda(n, f1, f2, fs)
% Butterworth passa-banda digital: protótipo de ordem n (2n polos),
% transformação bilinear com pré-distorção das bordas -> mesmo filtro que
% butter(n, [f1 f2]/(fs/2), 'bandpass'). Retorna n seções de 2ª ordem.
c   = 2*fs;
W1  = c*tan(pi*f1/fs);
W2  = c*tan(pi*f2/fs);
Bw  = W2 - W1;
W0q = W1*W2;
pk  = exp(1j*pi*(2*(1:n) + n - 1)/(2*n));      % polos do protótipo
d   = sqrt((pk*Bw).^2 - 4*W0q);
s   = [(pk*Bw + d)/2, (pk*Bw - d)/2];           % 2n polos analógicos
z   = (1 + s/c) ./ (1 - s/c);                   % bilinear
z   = z(imag(z) > 0);                           % um polo de cada par conjugado
if numel(z) ~= n
    error('sti_iec60268_16:filtro', ...
        'Falha no projeto do filtro de oitava / Octave filter design failed.');
end
A  = [ones(n, 1), -2*real(z(:)), abs(z(:)).^2];
B  = repmat([1 0 -1], n, 1);                    % zeros em z = +1 e z = -1
w0 = 2*atan(sqrt(W0q)/c);                       % centro (ganho unitário)
e  = exp(-1j*w0*(0:2)).';
H0 = prod((B*e) ./ (A*e));
B  = B * abs(H0)^(-1/n);
end

% ----------------------------------------------------------------------
function imprimir(R, en)
fprintf(txt(en, '\n=== STI – IEC 60268-16:2020, método indireto ===\n', ...
                '\n=== STI – IEC 60268-16:2020, indirect method ===\n'));
fprintf(txt(en, 'Origem: %s\n', 'Source: %s\n'), R.origem);
D = R.diagnosticoRI;
if isfield(D, 'janela_s')
    fprintf(txt(en, 'Janela: %.4f a %.4f s (%.2f s), fs = %g Hz\n', ...
                    'Window: %.4f to %.4f s (%.2f s), fs = %g Hz\n'), ...
        D.janela_s(1), D.janela_s(2), D.duracao_s, D.fs);
end
temRI = isfield(D, 'rhoRI_dB');
temSN = ~isempty(R.LsMedido);
cab = txt(en, '\n  Banda', '\n   Band');
if temSN, cab = [cab '   S+N(dB)']; end
cab = [cab txt(en, '  Sinal(dB)  Ruído(dB)  S/R(dB)', ' Signal(dB)  Noise(dB)  S/N(dB)')];
if temRI, cab = [cab txt(en, '  SNR_RI(dB)  T20(s)', '  IR_SNR(dB)  T20(s)')]; end
fprintf([cab '    MTI\n']);
for k = 1:7
    fprintf('%7d', R.fc(k));
    if temSN, fprintf('  %8.1f', R.LsMedido(k)); end
    fprintf('  %9.1f  %9.1f  %7.1f', R.Ls(k), R.Ln(k), R.SNR(k));
    if temRI, fprintf('  %10.1f  %6.2f', D.rhoRI_dB(k), D.T20_s(k)); end
    fprintf('   %.3f\n', R.MTI(k));
end
fprintf(txt(en, '\nSTI = %.2f  (%.4f)   Classe (Anexo F): %s', ...
                '\nSTI = %.2f  (%.4f)   Class (Annex F): %s'), R.STI, R.STI, R.classe);
if R.limiteSuperior, fprintf(txt(en, '   [limite superior]', '   [upper bound]')); end
fprintf(txt(en, '\nSTI só da RI (sem ruído e sem efeitos auditivos): %.2f\n', ...
                '\nSTI of the IR only (no noise, no auditory effects): %.2f\n'), R.STIsemRuido);
if ~isempty(R.verificacoes)
    fprintf(txt(en, '\nVerificações:\n', '\nChecks:\n'));
    fprintf('  %s\n', R.verificacoes{:});
end
fprintf('\n');
end

% ----------------------------------------------------------------------
function plotar(R, en)
figure('Name', sprintf('STI = %.2f', R.STI), 'Color', 'w');
cores = lines(7);
subplot(1, 2, 1); hold on;
for k = 1:7
    plot(R.fm, R.m0(:, k), '--', 'Color', cores(k, :), 'HandleVisibility', 'off');
    plot(R.fm, R.mFinal(:, k), '-o', 'Color', cores(k, :), 'MarkerSize', 4, ...
        'DisplayName', sprintf('%g Hz', R.fc(k)));
end
set(gca, 'XScale', 'log', 'XTick', [0.63 1 2 4 8 12.5]);
xlim([0.6 13]); ylim([0 1.05]); grid on; box on;
xlabel(txt(en, 'Frequência de modulação f_m (Hz)', 'Modulation frequency f_m (Hz)')); ylabel('m');
title(txt(en, 'MTF (tracejado: só a RI; contínuo: corrigida)', ...
              'MTF (dashed: IR only; solid: corrected)'));
legend('Location', 'southwest');

subplot(1, 2, 2);
bar(1:7, R.MTI);
set(gca, 'XTick', 1:7, 'XTickLabel', string(R.fc));
ylim([0 1]); grid on;
xlabel(txt(en, 'Banda de oitava (Hz)', 'Octave band (Hz)')); ylabel('MTI');
title(sprintf(txt(en, 'STI = %.2f (classe %s)', 'STI = %.2f (class %s)'), R.STI, R.classe));
end
