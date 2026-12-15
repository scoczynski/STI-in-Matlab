%% VALIDAÇÃO de sti_iec60268_16.m contra a IEC 60268-16:2020
%
% Teste 1 – Anexo M, Tabela M.2 (exemplo numérico completo da norma):
%           remove ruído/efeitos auditivos da MTF medida, adiciona os níveis
%           operacionais e deve chegar a STI = 0,509.
% Teste 2 – C.3.3: RI sintética A(t) = sin(2π fc t)·1000^(-t/RT60);
%           |m - m_teórico| <= 0,05 e erro sistemático do STI <= 0,01.
% Teste 3 – Filtros (A.3.2.2): atenuação >= 42 dB na fc das bandas adjacentes
%           e Butterworth próprio idêntico a butter + sosfilt (se houver o
%           Signal Processing Toolbox).
% Teste 4 – Subtração do ruído: Is = I(S+N) - In.
% Teste 5 – Comparação com ita_speech_transmission_index (opcional: se o
%           ITA-Toolbox e um arquivo .ita estiverem disponíveis).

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

clear; clc;
pasta = fileparts(mfilename('fullpath'));
addpath(pasta);
fc  = 1000 * 10.^((-9:3:9)/10);                  % frequências médias exatas
fm  = [0.63 0.8 1 1.25 1.6 2 2.5 3.15 4 5 6.3 8 10 12.5].';
Ak  = [46 27 12 6.5 7.5 8 12];
LaT = @(L) (L < 63).*(0.5*L - 65) + (L >= 63 & L < 67).*(1.8*L - 146.9) + ...
           (L >= 67 & L < 100).*(0.5*L - 59.8) + (L >= 100).*(-10);   % Tabela A.2
resultados = struct('nome', {}, 'ok', {});

%% ===================== TESTE 1 – Tabela M.2 ============================
fprintf('===== TESTE 1: Anexo M, Tabela M.2 =====\n');
% Seção 1 da Tabela M.2: MTF medida (com ruído, mascaramento e limiar)
mM2 = [0.98168 0.95224 0.95982 0.96882 0.97897 0.98340 0.99414
       0.96649 0.92808 0.94078 0.95381 0.96897 0.97641 0.99214
       0.94521 0.89688 0.91373 0.93279 0.95497 0.96541 0.98915
       0.91887 0.86165 0.88067 0.90777 0.93898 0.95242 0.98416
       0.88443 0.81937 0.83558 0.87274 0.91498 0.93243 0.97817
       0.84998 0.78414 0.79250 0.83771 0.88998 0.91145 0.97118
       0.81452 0.74992 0.74942 0.79868 0.86198 0.88846 0.96120
       0.77197 0.71468 0.71636 0.75964 0.83198 0.86348 0.95022
       0.73955 0.67845 0.69131 0.72962 0.79998 0.83649 0.93824
       0.72436 0.62308 0.66526 0.72061 0.77198 0.81051 0.92626
       0.71321 0.55262 0.64322 0.70760 0.74498 0.78452 0.91317
       0.66864 0.51538 0.61116 0.66356 0.71998 0.76354 0.90131
       0.58962 0.47914 0.54503 0.60251 0.69298 0.74755 0.89033
       0.55315 0.44190 0.51297 0.60151 0.67798 0.73555 0.88135];
Ls1 = [73.0 70.0 72.0 68.2 62.2 56.2 52.0];     % sinal durante a medição
Ln1 = [62.0 56.0 50.0 44.0 39.5 35.0 29.0];     % ruído durante a medição

% Passos 3 e 4 do Anexo M: remover efeitos auditivos e ruído
Is1 = 10.^(Ls1/10);  In1 = 10.^(Ln1/10);  I1 = Is1 + In1;  L1 = 10*log10(I1);
Iam1 = zeros(1, 7);
for k = 2:7, Iam1(k) = 10^(LaT(L1(k-1))/10) * I1(k-1); end
C1 = Is1 ./ (Is1 + In1);                         % ruído
C2 = I1 ./ (I1 + Iam1 + 10.^(Ak/10));            % auditivo
mLivre = mM2 ./ (C1 .* C2);

% Seção 3 da Tabela M.2 (MTF livre de ruído/efeitos auditivos), 1ª e última linhas
ref3 = [1.06162 1.00016 0.96800 0.98229 0.99478 0.99249 0.99976
        0.59819 0.46414 0.51735 0.60987 0.68893 0.74235 0.88633];
e3 = max(abs(mLivre([1 14], :) - ref3), [], 'all');

% Passos 5 e 6 com os níveis operacionais da Seção 4 -> função testada
Ls2 = [79.0 82.9 79.2 73.2 67.2 61.2 55.2];
Ln2 = [67.0 70.0 72.0 68.0 65.0 63.0 60.0];
[STI1, R1] = sti_iec60268_16(mLivre, Ls2, Ln2, 'verbose', false);

ref5   = [0.99814 0.94761 0.78860 0.72687 0.60997 0.39183 0.24801];   % Seção 5, fm = 0,63 Hz
refLa  = [NaN -20.167 -18.241 -19.821 -22.627 -25.176 -29.535];      % Seção 4
refMTI = [0.75013 0.65686 0.57136 0.55622 0.51345 0.40721 0.33022];   % Seção 6c
e5   = max(abs(R1.m(1, :) - ref5));
eLa  = max(abs(R1.La(2:7) - refLa(2:7)));
eMTI = max(abs(R1.MTI - refMTI));
fprintf('Seção 3 (MTF limpa):  erro máx. = %.1e\n', e3);
fprintf('Seção 4 (La):         erro máx. = %.1e dB\n', eLa);
fprintf('Seção 5 (MTF final):  erro máx. = %.1e\n', e5);
fprintf('Seção 6 (MTI):        erro máx. = %.1e\n', eMTI);
fprintf('STI = %.4f  (norma: 0,509)\n', STI1);
t1 = e3 < 2e-4 && eLa < 2e-3 && e5 < 2e-4 && eMTI < 2e-4 && abs(STI1 - 0.509) < 5e-4;
fprintf('TESTE 1: %s\n\n', passou(t1));
resultados(end+1) = struct('nome', 'Tabela M.2', 'ok', t1);

%% ===================== TESTE 2 – C.3.3 =================================
fprintf('===== TESTE 2: C.3.3 – RI sintética com decaimento exponencial =====\n');
fs  = 44100;
RTs = [0.125 0.25 0.5 1 2 4 8];
modos = {'reversa', 'fasezero'};             % 'reversa' é o padrão normativo
for im = 1:numel(modos)
    erroMax = zeros(size(RTs));  dSTI = zeros(size(RTs));
    fprintf('Filtragem ''%s'':\n', modos{im});
    fprintf('   RT60(s)  |m-m_teo| máx.   STI_IR   STI_teo   ΔSTI\n');
    for r = 1:numel(RTs)
        RT  = RTs(r);
        T   = max(1.6, 2.5*RT);              % decai >= 150 dB dentro da janela
        t   = (0:round(T*fs) - 1).' / fs;
        mIR = zeros(14, 7);
        for k = 1:7
            A = sin(2*pi*fc(k)*t) .* 1000.^(-t/RT);                       % (C.2)
            [~, Rk] = sti_iec60268_16(struct('h', A, 'fs', fs), [], [], ...
                'janela', [0 Inf], 'filtragem', modos{im}, 'verbose', false);
            mIR(:, k) = Rk.m0(:, k);
        end
        mTeo = repmat(1 ./ sqrt(1 + (2*pi*fm*RT/log(1e6)).^2), 1, 7);   % (C.3)
        erroMax(r) = max(abs(mIR - mTeo), [], 'all');
        sIR  = sti_iec60268_16(mIR,  [], [], 'verbose', false);
        sTeo = sti_iec60268_16(mTeo, [], [], 'verbose', false);
        dSTI(r) = sIR - sTeo;
        fprintf('%9.3f  %14.4f   %6.4f   %7.4f  %+7.4f\n', RT, erroMax(r), sIR, sTeo, dSTI(r));
    end
    tm = all(erroMax <= 0.05) && all(abs(dSTI) <= 0.01);
    fprintf('  -> %s (limites: 0,05 em m e 0,01 em STI)\n\n', passou(tm));
    if strcmp(modos{im}, 'reversa')
        t2 = tm;
    end
end
fprintf('TESTE 2 (filtragem padrão ''reversa''): %s\n\n', passou(t2));
resultados(end+1) = struct('nome', 'C.3.3', 'ok', t2);

%% ===================== TESTE 3 – filtros ================================
fprintf('===== TESTE 3: filtros de oitava (A.3.2.2, C.4.1) =====\n');
rng(1);
t  = (0:round(2*fs) - 1).' / fs;
hT = randn(size(t)) .* exp(-6.9*t/0.8);          % RI de teste (ruído com decaimento)
[~, R3] = sti_iec60268_16(struct('h', hT, 'fs', fs), [], [], 'janela', [0 Inf], 'verbose', false);
aten = R3.diagnosticoRI.atenuacaoAdjacente_dB;
fprintf('Atenuação na fc das bandas adjacentes (dB): %s\n', mat2str(round(aten, 1)));
t3 = all(aten >= 42);
if exist('butter', 'file') == 2 && exist('sosfilt', 'file') == 2
    G = 10^(3/10);  mRef = zeros(14, 7);
    for k = 1:7
        [z, p, g] = butter(8, [fc(k)/sqrt(G) fc(k)*sqrt(G)]/(fs/2), 'bandpass');
        y = flipud(sosfilt(zp2sos(z, p, g), flipud(hT)));
        E = y.^2;
        mRef(:, k) = abs(exp(-1j*2*pi*t*fm.').' * E) / sum(E);
    end
    eF = max(abs(R3.m0 - mRef), [], 'all');
    fprintf('MTF com Butterworth próprio vs butter + sosfilt: diferença máx. = %.1e\n', eF);
    t3 = t3 && eF < 1e-9;
else
    fprintf('Signal Processing Toolbox ausente: comparação com butter ignorada.\n');
end
fprintf('TESTE 3: %s\n\n', passou(t3));
resultados(end+1) = struct('nome', 'Filtros', 'ok', t3);

%% ===================== TESTE 4 – subtração do ruído ====================
fprintf('===== TESTE 4: subtração energética do ruído =====\n');
LsN = [60 58 55 50 47 40 30];
Ln  = [50 52 54 49.5 47 41 20];                  % inclui S+N = N e S+N < N
[~, R4] = sti_iec60268_16(struct('h', hT, 'fs', fs), LsN, Ln, 'janela', [0 Inf], ...
    'sinalIncluiRuido', true, 'verbose', false);
esperado = 10*log10(10.^(LsN/10) - 10.^(Ln/10));
validas  = LsN > Ln;
e4 = max(abs(R4.Ls(validas) - esperado(validas)));
fprintf('Ls = 10 lg(10^(S+N/10) - 10^(N/10)): erro máx. = %.1e dB\n', e4);
fprintf('Bandas com S+N <= N marcadas: %s (esperado: %s)\n', ...
    mat2str(fc(R4.bandasInvalidas), 4), mat2str(fc(~validas), 4));
t4 = e4 < 1e-10 && isequal(R4.bandasInvalidas, ~validas) && all(R4.Ls(~validas) == -Inf) ...
     && all(R4.mFinal(:, ~validas) == 0, 'all');
fprintf('TESTE 4: %s\n\n', passou(t4));
resultados(end+1) = struct('nome', 'Subtração do ruído', 'ok', t4);

%% ===================== TESTE 5 – comparação com o ITA (opcional) =======
fprintf('===== TESTE 5: comparação com ita_speech_transmission_index (opcional) =====\n');
arq = '';     % caminho de um arquivo .ita para comparar (opcional)
if isempty(arq)
    arq = fullfile(fileparts(pasta), 'Classroom study La Salle', 'S1M2_talk.ita');
end
if exist('ita_speech_transmission_index', 'file') == 2 && isfile(arq)
    ir   = ita_time_crop(ita_read(arq), [0 3], 'time');
    sITA = ita_speech_transmission_index(ir);
    sNos = sti_iec60268_16(arq, [], [], 'janela', [0 3], 'verbose', false);
    fprintf('Sem níveis, janela 0–3 s:  ITA = %.4f   sti_iec60268_16 = %.4f   (dif. %+.4f)\n', ...
        sITA, sNos, sNos - sITA);
    fprintf(['(diferenças esperadas: filtros do ITA com 32,6 dB na banda adjacente e fase zero; ' ...
             'aqui >= 42 dB e filtragem reversa)\n']);
else
    fprintf('ITA-Toolbox ou arquivo .ita não disponível: teste ignorado.\n');
end

fprintf('\n===== RESUMO =====\n');
for i = 1:numel(resultados)
    fprintf('  %-22s %s\n', resultados(i).nome, passou(resultados(i).ok));
end
fprintf('RESULTADO GERAL: %s\n', passou(all([resultados.ok])));


%% ----------------------------------------------------------------------
function s = passou(tf)
if tf, s = 'PASSOU'; else, s = 'FALHOU'; end
end
