function [x, fs] = ler_resposta_impulso(arquivo, idioma)
%LER_RESPOSTA_IMPULSO  Lê uma resposta ao impulso de arquivo .ita, .wav ou .flac
%
%   [x, fs] = ler_resposta_impulso(arquivo)
%   [x, fs] = ler_resposta_impulso(arquivo, idioma)   idioma: 'pt' (padrão) ou 'en'
%
%   x  : amostras (N x canais), double
%   fs : taxa de amostragem (Hz)
%
%   .ita : usa ita_read se o ITA-Toolbox estiver no path; caso contrário lê
%          o MAT-file diretamente (formato gravado por ita_write_ita), sem
%          precisar do ITA-Toolbox.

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

if nargin < 2 || isempty(idioma), idioma = 'pt'; end
en = strcmpi(idioma, 'en');

arquivo = char(arquivo);
if ~isfile(arquivo)
    error('ler_resposta_impulso:arquivo', ...
        txt(en, 'Arquivo não encontrado: %s', 'File not found: %s'), arquivo);
end
[~, ~, ext] = fileparts(arquivo);

switch lower(ext)
    case '.ita'
        [x, fs] = lerIta(arquivo, en);
    case {'.wav', '.flac', '.aif', '.aiff', '.ogg'}
        [x, fs] = audioread(arquivo);
    otherwise
        error('ler_resposta_impulso:extensao', txt(en, ...
            'Extensão não suportada: %s (use .ita, .wav ou .flac).', ...
            'Unsupported extension: %s (use .ita, .wav or .flac).'), ext);
end
if isvector(x), x = x(:); end
x  = double(x);
fs = double(fs);
if isempty(x) || ~all(isfinite(x(:)))
    error('ler_resposta_impulso:dados', txt(en, ...
        'O arquivo não contém amostras válidas.', ...
        'The file does not contain valid samples.'));
end
end

% ----------------------------------------------------------------------
function [x, fs] = lerIta(arquivo, en)
if exist('ita_read', 'file') == 2
    obj = ita_read(arquivo);
    obj = obj(1);
    x  = obj.timeData;
    fs = obj.samplingRate;
    return
end

estadoAvisos = warning('off', 'all');            % classes do ITA ausentes
restaurar    = onCleanup(@() warning(estadoAvisos));
S = load(arquivo, '-mat');
if ~isfield(S, 'ITA_TOOLBOX_AUDIO_OBJECT')
    error('ler_resposta_impulso:ita', txt(en, ...
        'Formato .ita antigo/desconhecido: adicione o ITA-Toolbox ao path para lê-lo.', ...
        'Old/unknown .ita format: add the ITA-Toolbox to the path to read it.'));
end
o = S.ITA_TOOLBOX_AUDIO_OBJECT(1);
if ~isstruct(o)                                   % objeto já instanciado
    x = o.timeData;  fs = o.samplingRate;
    return
end
d = double(o.data);
if isfield(o, 'dataFactor') && ~isempty(o.dataFactor)
    d = d * double(o.dataFactor);
end
fs = double(o.samplingRate);
if strcmpi(o.domain, 'time')
    x = d;
else
    % Espectro unilateral do ITA -> tempo (mesma normalização de ita_ifft,
    % número par de amostras, padrão do ITA)
    N = 2*(size(d, 1) - 1);
    if isfield(o, 'signalType') && strcmpi(o.signalType, 'power')
        d = d * N;
        d(2:end-1, :) = d(2:end-1, :) / sqrt(2);
        d(end, :)     = d(end, :) * sqrt(2);
    end
    d(1, :)   = real(d(1, :));
    d(end, :) = real(d(end, :));
    x = ifft([d; conj(d(end-1:-1:2, :))], 'symmetric');
end
end

% ----------------------------------------------------------------------
function s = txt(en, pt, eng)
if en, s = eng; else, s = pt; end
end
