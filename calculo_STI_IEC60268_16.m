%% STI – IEC 60268-16:2020 por script (alternativa à interface gráfica)
%
% Para uso interativo, execute:   STI_App
%
% Este script faz o mesmo cálculo da interface para uma ou várias medições
% (útil para processar muitos pontos de uma vez):
%   - resposta ao impulso (.ita, .wav ou .flac)
%   - níveis medidos por banda de oitava, em dB SPL (Leq):
%       S+N : sinal + ruído (sinal de teste/fala ligado, com o ruído presente)
%       N   : ruído de fundo (sinal desligado)
%
% O sinal é obtido por subtração energética, Is = I(S+N) - In (A.2.3), e o
% STI é calculado conforme a IEC 60268-16:2020 (ver sti_iec60268_16.m).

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
addpath(fileparts(mfilename('fullpath')));

%% ===================== OPÇÕES COMUNS ===================================
janela           = [0 3];  % [início fim] em s; a RI é usada a partir de t = 0
efeitosAuditivos = true;   % A.4 (desligue só se os níveis não forem dB SPL)
compensarRuidoRI = false;  % Anexo M, passo 4, para o ruído da própria RI

%% ===================== MEDIÇÕES ========================================
% Uma linha por ponto: { arquivo da RI, S+N (125 … 8k Hz), N (125 … 8k Hz) }
% Deixe {} para escolher um arquivo e digitar os níveis na janela de comando.
medicoes = {};

if isempty(medicoes)
    [f, p] = uigetfile({'*.ita;*.wav;*.flac', 'Resposta ao impulso'}, 'Selecione a RI');
    if isequal(f, 0), return; end
    fprintf('Bandas: 125 250 500 1000 2000 4000 8000 Hz\n');
    SN = input('S+N (dB SPL), 7 valores entre colchetes: ');
    N  = input('Ruído de fundo (dB SPL), 7 valores entre colchetes: ');
    medicoes = {fullfile(p, f), SN, N};
end

%% ===================== CÁLCULO =========================================
nM = size(medicoes, 1);
STI = zeros(nM, 1);  STIsala = zeros(nM, 1);  nErros = zeros(nM, 1);
MTI = zeros(nM, 7);
for i = 1:nM
    [STI(i), R] = sti_iec60268_16(medicoes{i, 1}, medicoes{i, 2}, medicoes{i, 3}, ...
        'sinalIncluiRuido', true, 'janela', janela, ...
        'efeitosAuditivos', efeitosAuditivos, 'compensarRuidoRI', compensarRuidoRI, ...
        'verbose', nM == 1, 'grafico', nM == 1);
    STIsala(i) = R.STIsemRuido;
    nErros(i)  = sum(startsWith(R.verificacoes, '✗'));
    MTI(i, :)  = R.MTI;
end

if nM > 1
    [~, nomes] = cellfun(@fileparts, medicoes(:, 1), 'UniformOutput', false);
    resumo = table(string(nomes), round(STI, 3), round(STIsala, 3), nErros, ...
        'VariableNames', {'Medicao', 'STI', 'STI_semRuido', 'RequisitosNaoCumpridos'});
    disp(resumo);
    fprintf('Média espacial do STI: %.2f (desvio-padrão %.2f)\n', mean(STI), std(STI));
end
