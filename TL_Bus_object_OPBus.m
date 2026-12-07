%% -----------------------Info--------------------------
% Developed Using Matlab2022b
% Updated Author : Vishal patil
% Date: 10-06-2026
% DESCRIPTION:
% This will create .mst bus objects by taking model which has TL output ports
% 
%--------------------------*---------------------------
%% Executing Testcases
%% User inputs
modelName = 'AL_Retraction_Confidence';
blockPath = 'AL_Retraction_Confidence';
busName   = 'MyBus';


%% Load model
load_system(modelName);

%% STEP 1: Get all blocks (do NOT rely only on MaskType)
allBlocks = find_system(blockPath, ...
    'SearchDepth', Inf, ...
    'FollowLinks', 'on', ...
    'LookUnderMasks', 'all');

outports = {};

%% STEP 2: Identify TargetLink Inports
for i = 1:length(allBlocks)
    blk = allBlocks{i};

    try
        maskType = get_param(blk, 'MaskType');

        % Identify TargetLink output ports by their mask type.
        if strcmp(maskType, 'TL_Outport')
            outports{end+1} = blk; %#ok<SAGROW>
            continue;
        end

    
    catch
        % Ignore non-TL blocks
    end
end

if isempty(outports)
    error('No TargetLink output ports found.');
end

%% STEP 3: Sort based on port number (serial order)
portNumbers = zeros(length(outports),1);

for i = 1:length(outports)
    try
        portNumbers(i) = str2double(get_param(outports{i}, 'Port'));
    catch
        portNumbers(i) = i;
    end
end

[~, idx] = sort(portNumbers);
outports = outports(idx);

%% STEP 4: Create Bus Elements
busElems = Simulink.BusElement.empty;

for i = 1:length(outports)
    blk = outports{i};

    %% Signal name
    sigName = get_param(blk, 'Name');

    %% Read datatype from TargetLink "Type" field
    dt = 'double'; % fallback

    try
        dt = get_param(blk, 'MaskValues');  %main (your mask "Type")
    catch
        try
            dt = get_param(blk, 'data_type'); % fallback
        catch
        end
    end

    % MaskValues is commonly returned as a cell array for TL_Outport
    % blocks. Convert all values to one character vector before parsing.
    if iscell(dt)
        dt = strjoin(string(dt), ' ');
    elseif isstring(dt)
        dt = strjoin(dt, ' ');
    end
    dt = char(dt);

    % Extract the TargetLink variable path from the mask parameters.
    tokens = regexp(dt, '''variable''\s*,\s*''([^'']+)''', ...
        'tokens', 'once');

    if isempty(tokens)
        warning('Skipping TargetLink output port "%s": variable path not found.', sigName);
        continue;
    end
    varPath = tokens{1};

    % Add required prefix and read the TargetLink datatype.
    finalPath = ['/Pool/Variables/' varPath];
    dt = dsdd('get', finalPath, 'Type');

    %% Map TargetLink datatype → Simulink datatype
    % dsdd can return the type as a cell array or string array. Convert
    % it to one scalar character vector before using it in SWITCH.
    if iscell(dt)
        dt = dt{1};
    end
    if isstring(dt)
        dt = dt(1);
    end
    dt = char(dt);
    dt = strtrim(dt);

    switch lower(dt)
        case {'bool','boolean'}
            slType = 'boolean';
        case {'uint8'}
            slType = 'uint8';
        case {'uint16'}
            slType = 'uint16';
        case {'uint32'}
            slType = 'uint32';
        case {'int8'}
            slType = 'int8';
        case {'int16'}
            slType = 'int16';
        case {'int32'}
            slType = 'int32';
        case {'single','float32'}
            slType = 'single';
        case {'double','float64'}
            slType = 'double';
        otherwise
            slType = 'double';
    end

    %% Create Bus Element
    elem = Simulink.BusElement;
    elem.Name       = sigName;
    elem.DataType   = slType;
    elem.Dimensions = 1;
    elem.SampleTime = -1;
    elem.Complexity = 'real';

    busElems(i) = elem;
end

%% STEP 5: Create Bus Object
busObj = Simulink.Bus;
busObj.Elements = busElems;

assignin('base', busName, busObj);

disp(['Bus object "' busName '" created successfully from TargetLink ports']);