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
modelName = 'your_Model_Name';
blockPath = 'your_Model_Name';
busName   = 'MyBus';


%% Load model
load_system(modelName);

%% STEP 1: Get all blocks (do NOT rely only on MaskType)
allBlocks = find_system(blockPath, ...
    'SearchDepth', 1, ...
    'FollowLinks', 'on', ...
    'LookUnderMasks', 'all');

outports = {};

%% STEP 2: Identify TargetLink Inports
for i = 1:length(allBlocks)
    blk = allBlocks{i};

    try
        maskType = get_param(blk, 'MaskType');

        % Case 1: If MaskType is TL_Inport (your requested condition)
        if strcmp(maskType, 'TL_Outport')
            outports{end+1} = blk; %#ok<SAGROW>
            continue;
        end

    
    catch
        % Ignore non-TL blocks
    end
end

if isempty(outports)
    error('No TargetLink input ports found.');
end

%% STEP 3: Sort based on port number (serial order)
portNumbers = zeros(length(outports),1);

for i = 1:length(outports)
    try
        portNumbers(i) = str2double(get_param(inports{i}, 'Port'));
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

    tokens = regexp(dt, '''variable'',''(.*?)''', 'tokens');


if ~isempty(tokens)
    varPath = tokens{1}{1};
else
    error('Variable path not found');
end

% Add required prefix
finalPath = ['/Pool/Variables/' varPath];
finalPath = strcat(finalPath{1}, finalPath{2});
dt=dsdd('get', finalPath, 'Type');

    %% Map TargetLink datatype → Simulink datatype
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