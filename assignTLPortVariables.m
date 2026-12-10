function report = assignTLPortVariables(modelName, varargin)
% assignTLPortVariables
%% -----------------------Info--------------------------
% Developed Using Matlab2025sb
% Updated Author : Vishal patil
% Date: 07-12-2026
% DESCRIPTION:
% This script will verify the synchronization between Model and DD
%--------------------------*---------------------------
%% use unction assignTLPortVariables

% Matches TargetLink Inport/Outport block names with variables in the
% currently open TargetLink Data Dictionary, optionally assigns the DD
% variable, and creates a multi-sheet Excel report.
%
% Matching priority:
%   1. Exact match
%   2. Remove prefix through first underscore from both names
%   3. Fallback: remove first 2, 3, 4, or 5 characters from both names
%
% Example dry run:
%   report = assignTLPortVariables('AL_Retraction_Confidence', ...
%       'DDRoot','/','DryRun',true);
%
% Example assignment:
%   report = assignTLPortVariables('AL_Retraction_Confidence', ...
%       'DDRoot','/','DryRun',false);
%
% The required TargetLink Data Dictionary must already be open.

    parser = inputParser;
    addRequired(parser,'modelName',@(x)ischar(x)||isstring(x));
    addParameter(parser,'DDRoot','/',@(x)ischar(x)||isstring(x));
    addParameter(parser,'DryRun',true,@(x)islogical(x)&&isscalar(x));
    addParameter(parser,'SkipCharacters',[2 3 4 5], ...
        @(x)isnumeric(x)&&isvector(x)&&all(isfinite(x))&& ...
        all(x>=0)&&all(fix(x)==x));
    addParameter(parser,'MinimumRemainingLength',8, ...
        @(x)isnumeric(x)&&isscalar(x)&&isfinite(x)&&x>=1&&fix(x)==x);
    addParameter(parser,'CaseSensitive',true, ...
        @(x)islogical(x)&&isscalar(x));
    addParameter(parser,'DDPrefix','', ...
        @(x)ischar(x)||isstring(x));
    addParameter(parser,'FollowLinks','on', ...
        @(x)any(strcmpi(string(x),["on","off"])));
    addParameter(parser,'LookUnderMasks','all', ...
        @(x)ischar(x)||isstring(x));
    addParameter(parser,'ReportFolder',pwd, ...
        @(x)ischar(x)||isstring(x));
    addParameter(parser,'ReportFileName','', ...
        @(x)ischar(x)||isstring(x));
    addParameter(parser,'TLInportMaskType','TL_Inport', ...
        @(x)ischar(x)||isstring(x));
    addParameter(parser,'TLOutportMaskType','TL_Outport', ...
        @(x)ischar(x)||isstring(x));
    addParameter(parser,'TLVariableProperties', ...
        {'output.variable','output(1).variable'}, ...
        @(x)iscell(x)&&all(cellfun(@(v)ischar(v)||isstring(v),x)));
    parse(parser,modelName,varargin{:});

    modelName = char(parser.Results.modelName);
    ddRoot = char(parser.Results.DDRoot);
    dryRun = parser.Results.DryRun;
    skipCharacters = unique(parser.Results.SkipCharacters,'stable');
    minimumRemainingLength = parser.Results.MinimumRemainingLength;
    caseSensitive = parser.Results.CaseSensitive;
    ddPrefix = strtrim(char(parser.Results.DDPrefix));
    followLinks = char(parser.Results.FollowLinks);
    lookUnderMasks = char(parser.Results.LookUnderMasks);
    reportFolder = char(parser.Results.ReportFolder);
    reportFileName = char(parser.Results.ReportFileName);
    tlInportMaskType = char(parser.Results.TLInportMaskType);
    tlOutportMaskType = char(parser.Results.TLOutportMaskType);
    tlVariableProperties = cellfun(@char, ...
        parser.Results.TLVariableProperties,'UniformOutput',false);

    if exist('tl_get','file')==0
        error(['tl_get was not found. Initialize TargetLink or start MATLAB ' ...
            'from the dSPACE/TargetLink environment.']);
    end
    if exist('tl_set','file')==0
        error(['tl_set was not found. Initialize TargetLink or start MATLAB ' ...
            'from the dSPACE/TargetLink environment.']);
    end
    if exist('dsdd','file')==0
        error(['dsdd was not found. Initialize the dSPACE Data Dictionary ' ...
            'API before running this function.']);
    end

    if ~bdIsLoaded(modelName)
        try
            load_system(modelName);
        catch ME
            error('Could not load model "%s". Reason: %s',modelName,ME.message);
        end
    end
    modelRoot = bdroot(modelName);
    if isempty(modelRoot)
        error('Could not determine model root for "%s".',modelName);
    end

    if ~isfolder(reportFolder)
        error('Report folder does not exist: %s',reportFolder);
    end
    if isempty(reportFileName)
        % Use a stable filename so each run replaces the previous report.
        reportFileName = sprintf('%s_TL_Port_DD_Report.xlsx',modelRoot);
    end
    [~,~,ext] = fileparts(reportFileName);
    if isempty(ext)
        reportFileName = [reportFileName '.xlsx'];
    elseif ~strcmpi(ext,'.xlsx')
        error('Report filename must use the .xlsx extension.');
    end
    reportFile = fullfile(reportFolder,reportFileName);

    fprintf('\n========================================================\n');
    fprintf(' TARGETLINK INPUT/OUTPUT PORT TO DD VARIABLE CHECK\n');
    fprintf('========================================================\n');
    fprintf('Model                    : %s\n',modelRoot);
    fprintf('DD search root           : %s\n',ddRoot);
    fprintf('Dry run                  : %d\n',dryRun);
    fprintf('Skip character options   : %s\n', ...
        char(strjoin(string(skipCharacters),', ')));
    fprintf('Excel report             : %s\n',reportFile);
    fprintf('========================================================\n\n');

    % Search only TargetLink port blocks. Generic Simulink Inport/Outport
    % blocks are intermediate model interfaces and must not be assigned.
    inportBlocks = find_system(modelRoot,'FollowLinks',followLinks, ...
        'LookUnderMasks',lookUnderMasks,'Type','Block', ...
        'MaskType',tlInportMaskType);
    outportBlocks = find_system(modelRoot,'FollowLinks',followLinks, ...
        'LookUnderMasks',lookUnderMasks,'Type','Block', ...
        'MaskType',tlOutportMaskType);
    candidateBlocks = [inportBlocks(:);outportBlocks(:)];

    fprintf('Simulink Inport blocks found  : %d\n',numel(inportBlocks));
    fprintf('Simulink Outport blocks found : %d\n',numel(outportBlocks));

    ddVariables = getAllDDVariables(ddRoot);
    fprintf('DD Variable objects found     : %d\n\n',height(ddVariables));

    report = table( ...
        strings(0,1),strings(0,1),strings(0,1),strings(0,1), ...
        strings(0,1),strings(0,1),strings(0,1),strings(0,1), ...
        strings(0,1),zeros(0,1),zeros(0,1),strings(0,1), ...
        strings(0,1),strings(0,1),strings(0,1),strings(0,1), ...
        'VariableNames',{ ...
        'BlockPath','PortDirection','BlockType','PortName', ...
        'PortCoreName','MatchedDDName','DDCoreName','DDVariablePath', ...
        'CommonNormalizedName','PortRemovedCharacterCount', ...
        'DDRemovedCharacterCount','MatchStatus','MatchMethod', ...
        'TLProperty','AssignmentStatus','Details'});

    for blockIndex = 1:numel(candidateBlocks)
        blockPath = candidateBlocks{blockIndex};
        blockType = get_param(blockPath,'BlockType');
        portName = getPortName(blockPath);

        if strcmp(blockType,'Inport')
            portDirection = "MODEL_INPUT";
        elseif strcmp(blockType,'Outport')
            portDirection = "MODEL_OUTPUT";
        else
            portDirection = "UNKNOWN";
        end

        [isTLPort,supportedProperties] = ...
            getTargetLinkPortProperties(blockPath,blockType, ...
            tlVariableProperties);

        if ~isTLPort
            report = addReportRow(report,blockPath,portDirection,blockType, ...
                portName,"","","","","",0,0,"SKIPPED","NONE","", ...
                "Not assigned", ...
                "Block does not expose a supported TargetLink variable property");
            fprintf('[SKIPPED]       %-50s Not a supported TL port\n',portName);
            continue;
        end

        if isempty(portName)
            report = addReportRow(report,blockPath,portDirection,blockType, ...
                "","","","","","",0,0,"SKIPPED","NONE","", ...
                "Not assigned","TargetLink port name is empty");
            continue;
        end

        try
            matchResult = findMatchingDDVariables(ddVariables,portName, ...
                caseSensitive,skipCharacters,minimumRemainingLength,ddPrefix);
        catch ME
            report = addReportRow(report,blockPath,portDirection,blockType, ...
                portName,"","","","","",0,0,"SEARCH_ERROR","NONE","", ...
                "Not assigned",ME.message);
            fprintf('[SEARCH ERROR]  %-50s %s\n',portName,ME.message);
            continue;
        end

        if isempty(matchResult.Indices)
            report = addReportRow(report,blockPath,portDirection,blockType, ...
                portName,matchResult.PortCoreName,"","","", ...
                matchResult.CommonNormalizedNames,0,0,"NOT_MATCHED","NONE","", ...
                "Not assigned", ...
                "No exact, underscore-prefix, or character-skip match was found");
            fprintf('[NOT MATCHED]   %-50s %s\n',portName,blockPath);
            continue;
        end

        if numel(matchResult.Indices)>1 && strlength(string(ddPrefix))==0
            duplicateNames = ddVariables.Name(matchResult.Indices);
            selectedPrefix = chooseDDPrefix(portName,duplicateNames);
            if strlength(selectedPrefix)>0
                matchResult = findMatchingDDVariables(ddVariables,portName, ...
                    caseSensitive,skipCharacters,minimumRemainingLength, ...
                    selectedPrefix);
            end
        end

        if numel(matchResult.Indices)>1
            duplicateNames = ddVariables.Name(matchResult.Indices);
            duplicatePaths = ddVariables.Path(matchResult.Indices);
            report = addReportRow(report,blockPath,portDirection,blockType, ...
                portName,matchResult.PortCoreName,duplicateNames, ...
                matchResult.DDCoreNames,duplicatePaths, ...
                matchResult.CommonNormalizedNames, ...
                firstNumber(matchResult.PortRemovedCharacterCounts), ...
                firstNumber(matchResult.DDRemovedCharacterCounts), ...
                "DUPLICATE",matchResult.MatchMethod,"","Not assigned", ...
                sprintf('%d DD variables matched. Assignment blocked.', ...
                numel(matchResult.Indices)));
            fprintf('[DUPLICATE]     %-50s %d DD variables matched\n', ...
                portName,numel(matchResult.Indices));
            continue;
        end

        if isempty(matchResult.Indices)
            report = addReportRow(report,blockPath,portDirection,blockType, ...
                portName,matchResult.PortCoreName,"","","","",0,0, ...
                "NOT_MATCHED","NONE","","Not assigned", ...
                "No DD variable matched the selected prefix");
            continue;
        end

        matchedIndex = matchResult.Indices(1);
        matchedDDName = ddVariables.Name(matchedIndex);
        ddVariablePath = ddVariables.Path(matchedIndex);
        matchedDDCoreName = firstString(matchResult.DDCoreNames);
        commonNormalizedName = firstString(matchResult.CommonNormalizedNames);
        portRemovedCount = firstNumber(matchResult.PortRemovedCharacterCounts);
        ddRemovedCount = firstNumber(matchResult.DDRemovedCharacterCounts);

        if strlength(ddVariablePath)==0
            report = addReportRow(report,blockPath,portDirection,blockType, ...
                portName,matchResult.PortCoreName,matchedDDName, ...
                matchedDDCoreName,"",commonNormalizedName, ...
                portRemovedCount,ddRemovedCount,"MATCHED", ...
                matchResult.MatchMethod,"","Not assigned", ...
                "DD variable found, but its complete path could not be read");
            continue;
        end

        [assignmentSuccess,usedProperty,assignmentMessage, ...
            alreadyAssigned] = assignTargetLinkVariable(blockPath, ...
            supportedProperties,char(ddVariablePath),dryRun);

        if assignmentSuccess
            if alreadyAssigned
                assignmentStatus = "Already assigned";
                fprintf('[ALREADY ASSIGNED] %-43s -> %s\n', ...
                    portName,ddVariablePath);
            elseif dryRun
                assignmentStatus = "Dry run: not assigned";
                fprintf('[WOULD ASSIGN]   %-50s -> %s\n', ...
                    portName,ddVariablePath);
            else
                assignmentStatus = "Assigned";
                fprintf('[MATCHED]       %-50s -> %s\n', ...
                    portName,ddVariablePath);
            end
        else
            assignmentStatus = "Assignment failed";
            usedProperty = "";
            fprintf('[ASSIGN FAILED] %-50s %s\n',portName,assignmentMessage);
        end

        report = addReportRow(report,blockPath,portDirection,blockType, ...
            portName,matchResult.PortCoreName,matchedDDName, ...
            matchedDDCoreName,ddVariablePath,commonNormalizedName, ...
            portRemovedCount,ddRemovedCount,"MATCHED", ...
            matchResult.MatchMethod,usedProperty,assignmentStatus, ...
            assignmentMessage);
    end

    inputPortReport = report(report.PortDirection=="MODEL_INPUT",:);
    outputPortReport = report(report.PortDirection=="MODEL_OUTPUT",:);
    exactMatchReport = report(report.MatchMethod=="EXACT_MATCH",:);
    underscorePrefixReport = report( ...
        report.MatchMethod=="PREFIX_BEFORE_UNDERSCORE_MATCH",:);
    characterSkipReport = report( ...
        report.MatchMethod=="PREFIX_CHARACTER_SKIP_MATCH",:);
    matchedReport = report(report.MatchStatus=="MATCHED",:);
    notMatchedReport = report(report.MatchStatus=="NOT_MATCHED",:);
    duplicateReport = report(report.MatchStatus=="DUPLICATE",:);
    assignedReport = report(report.AssignmentStatus=="Assigned",:);
    skippedReport = report(report.MatchStatus=="SKIPPED",:);
    errorReport = report(report.MatchStatus=="SEARCH_ERROR" | ...
        report.AssignmentStatus=="Assignment failed",:);

    totalRows = height(report);
    inputPortCount = sum(report.PortDirection=="MODEL_INPUT");
    outputPortCount = sum(report.PortDirection=="MODEL_OUTPUT");
    matchedCount = sum(report.MatchStatus=="MATCHED");
    exactMatchCount = sum(report.MatchStatus=="MATCHED" & ...
        report.MatchMethod=="EXACT_MATCH");
    underscorePrefixCount = sum(report.MatchStatus=="MATCHED" & ...
        report.MatchMethod=="PREFIX_BEFORE_UNDERSCORE_MATCH");
    characterSkipCount = sum(report.MatchStatus=="MATCHED" & ...
        report.MatchMethod=="PREFIX_CHARACTER_SKIP_MATCH");
    notMatchedCount = sum(report.MatchStatus=="NOT_MATCHED");
    duplicateCount = sum(report.MatchStatus=="DUPLICATE");
    assignedCount = sum(report.AssignmentStatus=="Assigned");
    dryRunCount = sum(report.AssignmentStatus=="Dry run: not assigned");
    failedCount = sum(report.AssignmentStatus=="Assignment failed");
    skippedCount = sum(report.MatchStatus=="SKIPPED");
    inputAssignedCount = sum(report.PortDirection=="MODEL_INPUT" & ...
        report.AssignmentStatus=="Assigned");
    outputAssignedCount = sum(report.PortDirection=="MODEL_OUTPUT" & ...
        report.AssignmentStatus=="Assigned");

    summaryItem = ["Model";"DD Search Root";"Dry Run"; ...
        "Skip Character Options";"Total Report Rows"; ...
        "TargetLink Input Ports";"TargetLink Output Ports"; ...
        "All Matched Ports";"Exact Matches"; ...
        "Prefix Before Underscore Matches";"Character Skip Matches"; ...
        "Not Matched";"Duplicate Matches";"All Assigned"; ...
        "Input Ports Assigned";"Output Ports Assigned"; ...
        "Dry-Run Matches";"Assignment Failed";"Skipped Ports"];
    summaryValue = [string(modelRoot);string(ddRoot);string(dryRun); ...
        strjoin(string(skipCharacters),", ");string(totalRows); ...
        string(inputPortCount);string(outputPortCount);string(matchedCount); ...
        string(exactMatchCount);string(underscorePrefixCount); ...
        string(characterSkipCount);string(notMatchedCount); ...
        string(duplicateCount);string(assignedCount); ...
        string(inputAssignedCount);string(outputAssignedCount); ...
        string(dryRunCount);string(failedCount);string(skippedCount)];
    summaryTable = table(summaryItem,summaryValue, ...
        'VariableNames',{'Item','Value'});

    fprintf('\n========================================================\n');
    fprintf(' TARGETLINK PORT/DD MATCHING SUMMARY\n');
    fprintf('========================================================\n');
    fprintf('Total report rows          : %d\n',totalRows);
    fprintf('TL input ports             : %d\n',inputPortCount);
    fprintf('TL output ports            : %d\n',outputPortCount);
    fprintf('Matched                    : %d\n',matchedCount);
    fprintf('  Exact matches            : %d\n',exactMatchCount);
    fprintf('  Underscore-prefix matches: %d\n',underscorePrefixCount);
    fprintf('  Character-skip matches   : %d\n',characterSkipCount);
    fprintf('Not matched                : %d\n',notMatchedCount);
    fprintf('Duplicate matches          : %d\n',duplicateCount);
    fprintf('Assigned                   : %d\n',assignedCount);
    fprintf('Assignment failed          : %d\n',failedCount);
    fprintf('Skipped                    : %d\n',skippedCount);
    fprintf('========================================================\n\n');

    try
        if isfile(reportFile), delete(reportFile); end
        writetable(summaryTable,reportFile,'Sheet','Summary');
        writetable(report,reportFile,'Sheet','All Ports');
        writetable(inputPortReport,reportFile,'Sheet','Input Ports');
        writetable(outputPortReport,reportFile,'Sheet','Output Ports');
        writetable(exactMatchReport,reportFile,'Sheet','Exact Matches');
        writetable(underscorePrefixReport,reportFile,'Sheet','Underscore Prefix');
        writetable(characterSkipReport,reportFile,'Sheet','Character Skip');
        writetable(matchedReport,reportFile,'Sheet','All Matches');
        writetable(notMatchedReport,reportFile,'Sheet','Not Matched');
        writetable(duplicateReport,reportFile,'Sheet','Duplicates');
        writetable(assignedReport,reportFile,'Sheet','Assigned');
        writetable(errorReport,reportFile,'Sheet','Errors');
        writetable(skippedReport,reportFile,'Sheet','Skipped');
        fprintf('Excel report generated successfully:\n%s\n\n',reportFile);
    catch ME
        warning('Could not generate Excel report. Reason: %s',ME.message);
    end

    if ~dryRun && assignedCount>0
        set_param(modelRoot,'Dirty','on');
        fprintf('Model modified but not saved automatically. Save with:\n');
        fprintf('save_system(''%s'');\n\n',modelRoot);
    end
end

function ddVariables = getAllDDVariables(ddRoot)
    try
        allHandles = dsdd('Find',ddRoot,'ObjectKind','Variable');
    catch ME
        error(['dsdd Find failed. Confirm the correct DD is open and ' ...
            'DDRoot is valid. Original error: %s'],ME.message);
    end
    validHandles = zeros(numel(allHandles),1);
    validNames = strings(numel(allHandles),1);
    validPaths = strings(numel(allHandles),1);
    validCount = 0;
    for k = 1:numel(allHandles)
        objectName = getDDObjectName(allHandles(k));
        if strlength(objectName)==0, continue; end
        validCount = validCount+1;
        validHandles(validCount) = allHandles(k);
        validNames(validCount) = objectName;
        validPaths(validCount) = string(getDDObjectPath(allHandles(k)));
    end
    ddVariables = table(validHandles(1:validCount), ...
        validNames(1:validCount),validPaths(1:validCount), ...
        'VariableNames',{'Handle','Name','Path'});
end

function objectName = getDDObjectName(objectHandle)
    objectName = "";
    try
        value = dsdd('GetAttribute',objectHandle,'name');
    catch
        try
            value = dsdd('GetAttribute',objectHandle,'Name');
        catch
            return;
        end
    end
    if iscell(value)&&numel(value)==1, value=value{1}; end
    if ischar(value)||isstring(value)
        objectName = string(strtrim(string(value)));
    end
end

function objectPath = getDDObjectPath(objectHandle)
    objectPath = '';
    % Use normalizedPath so the value passed to tl_set is rooted at /Pool
    % rather than including the internal //DD0 workspace prefix.
    try
        objectPath = dsdd('GetAttribute',objectHandle,'normalizedPath');
    catch
        try
            objectPath = dsdd('GetAttribute',objectHandle,'path');
        catch
            try
                objectPath = dsdd('Get',objectHandle,'Path');
            catch
                objectPath = '';
            end
        end
    end
    if iscell(objectPath)&&isscalar(objectPath), objectPath=objectPath{1}; end
    objectPath = char(string(objectPath));
    objectPath = regexprep(objectPath,'^//DD\d+','');
    objectPath = regexprep(objectPath,'^/+','/');
end

function result = findMatchingDDVariables(ddVariables,portName, ...
    caseSensitive,skipCharacters,minimumRemainingLength,ddPrefix)

    result.Indices = [];
    result.MatchMethod = "NONE";
    result.PortCoreName = "";
    result.DDCoreNames = strings(0,1);
    result.CommonNormalizedNames = strings(0,1);
    result.PortRemovedCharacterCounts = zeros(0,1);
    result.DDRemovedCharacterCounts = zeros(0,1);

    ddNames = strtrim(ddVariables.Name);
    portName = strtrim(string(portName));

    % An explicit DD prefix resolves otherwise ambiguous normalized names.
    % For example, DDPrefix='RET' selects RET_ActivationLevel.
    if strlength(string(ddPrefix)) > 0
        prefixText = string(strtrim(ddPrefix));
        ddPrefixMask = startsWith(ddNames,prefixText + '_', ...
            'IgnoreCase',~caseSensitive);
    else
        ddPrefixMask = true(height(ddVariables),1);
    end
    if ~any(ddPrefixMask)
        result.MatchMethod = "NO_DD_PREFIX_MATCH";
        return;
    end
    if caseSensitive
        exactMask = strcmp(ddNames,portName);
    else
        exactMask = strcmpi(ddNames,portName);
    end
    exactMask = exactMask & ddPrefixMask;
    exactIndices = find(exactMask);
    if ~isempty(exactIndices)
        result.Indices = exactIndices;
        result.MatchMethod = "EXACT_MATCH";
        result.PortCoreName = portName;
        result.DDCoreNames = ddNames(exactIndices);
        result.CommonNormalizedNames = repmat(basicNormalizeName(portName), ...
            numel(exactIndices),1);
        result.PortRemovedCharacterCounts = zeros(numel(exactIndices),1);
        result.DDRemovedCharacterCounts = zeros(numel(exactIndices),1);
        return;
    end

    [portCoreName,portPrefixLength] = ...
        removePrefixThroughFirstUnderscore(portName);
    result.PortCoreName = portCoreName;
    portCoreNormalized = basicNormalizeName(portCoreName);

    if strlength(portCoreNormalized)>=minimumRemainingLength
        idx=zeros(0,1); cores=strings(0,1); norms=strings(0,1);
        pcounts=zeros(0,1); dcounts=zeros(0,1);
        for k=1:height(ddVariables)
            if ~ddPrefixMask(k), continue; end
            [ddCoreName,ddPrefixLength] = ...
                removePrefixThroughFirstUnderscore(ddNames(k));
            ddNorm = basicNormalizeName(ddCoreName);
            if strlength(ddNorm)>=minimumRemainingLength && ...
                    portCoreNormalized==ddNorm
                idx(end+1,1)=k; %#ok<AGROW>
                cores(end+1,1)=ddCoreName; %#ok<AGROW>
                norms(end+1,1)=ddNorm; %#ok<AGROW>
                pcounts(end+1,1)=portPrefixLength; %#ok<AGROW>
                dcounts(end+1,1)=ddPrefixLength; %#ok<AGROW>
            end
        end
        if ~isempty(idx)
            result.Indices=idx;
            result.MatchMethod="PREFIX_BEFORE_UNDERSCORE_MATCH";
            result.DDCoreNames=cores;
            result.CommonNormalizedNames=norms;
            result.PortRemovedCharacterCounts=pcounts;
            result.DDRemovedCharacterCounts=dcounts;
            return;
        end
    end

    portCandidates = createNameCandidates(portName,skipCharacters, ...
        minimumRemainingLength);
    if isempty(portCandidates), return; end

    idx=zeros(0,1); dcores=strings(0,1); norms=strings(0,1);
    pskips=zeros(0,1); dskips=zeros(0,1); pcores=strings(0,1);
    for k=1:height(ddVariables)
        ddCandidates = createNameCandidates(ddNames(k),skipCharacters, ...
            minimumRemainingLength);
        if isempty(ddCandidates), continue; end
        bestScore=inf; found=false; bp=0; bd=0; bn=""; bpc=""; bdc="";
        for p=1:height(portCandidates)
            for d=1:height(ddCandidates)
                if portCandidates.NormalizedName(p) ~= ...
                        ddCandidates.NormalizedName(d)
                    continue;
                end
                ps=portCandidates.SkipCount(p);
                ds=ddCandidates.SkipCount(d);
                if ps==0&&ds==0, continue; end
                score=ps+ds;
                if score<bestScore
                    bestScore=score; found=true; bp=ps; bd=ds;
                    bn=portCandidates.NormalizedName(p);
                    bpc=portCandidates.RemainingName(p);
                    bdc=ddCandidates.RemainingName(d);
                end
            end
        end
        if found
            idx(end+1,1)=k; %#ok<AGROW>
            pcores(end+1,1)=bpc; %#ok<AGROW>
            dcores(end+1,1)=bdc; %#ok<AGROW>
            norms(end+1,1)=bn; %#ok<AGROW>
            pskips(end+1,1)=bp; %#ok<AGROW>
            dskips(end+1,1)=bd; %#ok<AGROW>
        end
    end
    if isempty(idx), return; end
    result.Indices=idx;
    result.MatchMethod="PREFIX_CHARACTER_SKIP_MATCH";
    result.PortCoreName=strjoin(unique(pcores,'stable'),'; ');
    result.DDCoreNames=dcores;
    result.CommonNormalizedNames=norms;
    result.PortRemovedCharacterCounts=pskips;
    result.DDRemovedCharacterCounts=dskips;
end

function [coreName,removedCharacterCount] = ...
    removePrefixThroughFirstUnderscore(originalName)
    originalName = strtrim(string(originalName));
    positions = strfind(char(originalName),'_');
    if isempty(positions)
        coreName=originalName; removedCharacterCount=0; return;
    end
    firstUnderscore=positions(1);
    if firstUnderscore>=strlength(originalName)
        coreName=""; removedCharacterCount=firstUnderscore; return;
    end
    coreName=extractAfter(originalName,firstUnderscore);
    removedCharacterCount=firstUnderscore;
end

function candidates = createNameCandidates(originalName,skipCharacters, ...
    minimumRemainingLength)
    originalName=string(strtrim(string(originalName)));
    skipOptions=unique([0,skipCharacters(:)'],'stable');
    used=zeros(0,1); remaining=strings(0,1); normalized=strings(0,1);
    for k=1:numel(skipOptions)
        n=skipOptions(k);
        if strlength(originalName)<=n, continue; end
        if n==0, remName=originalName;
        else, remName=extractAfter(originalName,n); end
        normName=basicNormalizeName(remName);
        if strlength(normName)<minimumRemainingLength, continue; end
        if any(normalized==normName), continue; end
        used(end+1,1)=n; %#ok<AGROW>
        remaining(end+1,1)=remName; %#ok<AGROW>
        normalized(end+1,1)=normName; %#ok<AGROW>
    end
    candidates=table(used,remaining,normalized, ...
        'VariableNames',{'SkipCount','RemainingName','NormalizedName'});
end

function normalizedName = basicNormalizeName(originalName)
    % Preserve case: matching is case-sensitive by default for port/DD names.
    normalizedName=strtrim(string(originalName));
    normalizedName=regexprep(normalizedName,'[\s_\-]+','');
    normalizedName=regexprep(normalizedName,'[^A-Za-z0-9]','');
end

function [isTLPort,supportedProperties] = ...
    getTargetLinkPortProperties(blockPath,blockType,propertyCandidates)
    isTLPort=false; supportedProperties={};

    % TargetLink stores the variable on the output side of both TL_Inport
    % and TL_Outport blocks. The Simulink BlockType is not sufficient to
    % identify this because intermediate generic ports are also present.
    if strcmp(blockType,'Inport') || strcmp(blockType,'Outport')
        candidates=propertyCandidates;
    else
        return;
    end
    if isempty(candidates), return; end
    candidates=cellfun(@char,candidates,'UniformOutput',false);


    for k=1:numel(candidates)
        try
            [~,err]=tl_get(blockPath,candidates{k});
            if isempty(err)||err==0
                isTLPort=true;
                supportedProperties{end+1}=candidates{k}; %#ok<AGROW>
            end
        catch
        end
    end
end

function selectedPrefix = chooseDDPrefix(portName,duplicateNames)
    prefixes = strings(0,1);
    for k=1:numel(duplicateNames)
        name = string(duplicateNames(k));
        underscore = strfind(char(name),'_');
        if ~isempty(underscore)
            prefixes(end+1,1) = extractBefore(name,underscore(1)); %#ok<AGROW>
        end
    end
    prefixes = unique(prefixes(strlength(prefixes)>0),'stable');
    if isempty(prefixes)
        selectedPrefix = "";
        return;
    end
    fprintf('\nMultiple DD prefixes match port "%s":\n',portName);
    for k=1:numel(prefixes)
        fprintf('  %d) %s\n',k,prefixes(k));
    end
    selectedIndex = input(sprintf('Select DD prefix for %s (1-%d, 0=skip): ', ...
        portName,numel(prefixes)));
    if isempty(selectedIndex) || ~isscalar(selectedIndex) || ...
            selectedIndex<1 || selectedIndex>numel(prefixes) || ...
            fix(selectedIndex)~=selectedIndex
        selectedPrefix = "";
    else
        selectedPrefix = prefixes(selectedIndex);
    end
end

function portName = getPortName(blockPath)
    portName=char(string(get_param(blockPath,'Name')));
    portName=strtrim(regexprep(portName,'[\r\n]+',' '));
end

function [success,usedProperty,message,alreadyAssigned] = ...
    assignTargetLinkVariable(blockPath,propertyCandidates,ddVariablePath,dryRun)
    success=false; usedProperty=""; message=""; lastError="";
    alreadyAssigned=false;
    for k=1:numel(propertyCandidates)
        prop=propertyCandidates{k};
        try
            [currentValue,err]=tl_get(blockPath,prop);
            if ~isempty(err)&&isnumeric(err)&&err~=0, continue; end

            % Read the current assignment before changing anything. TargetLink
            % may return a character vector, string, cell, or scalar object.
            currentAssignment=extractTargetLinkAssignment(currentValue);
            requestedAssignment=normalizeTargetLinkAssignment(ddVariablePath);
            if strlength(currentAssignment)>0 && ...
                    strcmpi(currentAssignment,requestedAssignment)
                success=true;
                usedProperty=string(prop);
                alreadyAssigned=true;
                message="The correct DD variable is already assigned; no change was made";
                return;
            end

            if dryRun
                success=true; usedProperty=string(prop);
                if strlength(currentAssignment)>0
                    message="A different DD variable is assigned; dry run did not replace it";
                else
                    message="No DD variable is assigned; dry run did not modify the port";
                end
                return;
            end

            setErr=tl_set(blockPath,prop,ddVariablePath);
            if ~isempty(setErr)&&isnumeric(setErr)&&setErr~=0
                lastError=string(sprintf('tl_set returned error code %d for %s', ...
                    setErr,prop));
                continue;
            end
            success=true; usedProperty=string(prop);
            if strlength(currentAssignment)>0
                message="Incorrect DD variable replaced with the matched variable";
            else
                message="DD variable assigned successfully";
            end
            return;
        catch ME
            lastError=string(ME.message);
        end
    end
    if strlength(lastError)==0
        message="No compatible TargetLink variable property was found";
    else
        message="Assignment failed: "+lastError;
    end
end

function assignment = extractTargetLinkAssignment(value)
    assignment="";
    if iscell(value)
        if numel(value)==1, value=value{1}; else, return; end
    end
    if ischar(value)||isstring(value)
        assignment=normalizeTargetLinkAssignment(value);
    end
end

function assignment = normalizeTargetLinkAssignment(value)
    assignment=string(strtrim(string(value)));
    assignment=regexprep(assignment,'[\\\\/]+','/');
    assignment=regexprep(assignment,'^/+','');
    assignment=regexprep(assignment,'^Pool/Variables/','', 'ignorecase');
    assignment=regexprep(assignment,'^/Pool/Variables/','', 'ignorecase');
    assignment=string(strtrim(assignment));
end

function report = addReportRow(report,blockPath,portDirection,blockType, ...
    portName,portCoreName,matchedDDName,ddCoreName,ddVariablePath, ...
    commonNormalizedName,portRemovedCharacterCount, ...
    ddRemovedCharacterCount,matchStatus,matchMethod,tlProperty, ...
    assignmentStatus,details)
% Adds exactly one row. Empty/multi-value inputs are converted to scalars.
    row=height(report)+1;
    % Assign the complete row in one operation so MATLAB does not extend
    % only the first variable and fill the remaining columns with defaults.
    report(row,:) = {makeScalarString(blockPath), ...
        makeScalarString(portDirection),makeScalarString(blockType), ...
        makeScalarString(portName),makeScalarString(portCoreName), ...
        makeScalarString(matchedDDName),makeScalarString(ddCoreName), ...
        makeScalarString(ddVariablePath),makeScalarString(commonNormalizedName), ...
        makeScalarNumber(portRemovedCharacterCount), ...
        makeScalarNumber(ddRemovedCharacterCount),makeScalarString(matchStatus), ...
        makeScalarString(matchMethod),makeScalarString(tlProperty), ...
        makeScalarString(assignmentStatus),makeScalarString(details)};
    return;
end

function outputText = makeScalarString(inputValue)
    if nargin==0||isempty(inputValue), outputText=""; return; end
    try
        values=string(inputValue);
    catch
        outputText=""; return;
    end
    values(ismissing(values))="";
    values=values(:);
    values=values(strlength(strtrim(values))>0);
    if isempty(values), outputText="";
    else, outputText=string(strjoin(values,'; ')); outputText=outputText(1); end
end

function outputNumber = makeScalarNumber(inputValue)
    if nargin==0||isempty(inputValue)|| ...
            (~isnumeric(inputValue)&&~islogical(inputValue))
        outputNumber=0; return;
    end
    values=double(inputValue(:)); values=values(isfinite(values));
    if isempty(values), outputNumber=0; else, outputNumber=values(1); end
end

function outputText = firstString(inputValue)
    % Return the first non-empty scalar string from a string-like value.
    outputText = "";
    if nargin == 0 || isempty(inputValue)
        return;
    end

    try
        values = string(inputValue);
    catch
        return;
    end

    values = values(:);
    values = values(~ismissing(values));
    values = values(strlength(strtrim(values)) > 0);
    if ~isempty(values)
        outputText = values(1);
    end
end

function outputNumber = firstNumber(inputValue)
    % Return the first finite numeric value, or zero when none is available.
    outputNumber = 0;
    if nargin == 0 || isempty(inputValue)
        return;
    end

    try
        values = double(inputValue(:));
    catch
        return;
    end

    values = values(isfinite(values));
    if ~isempty(values)
        outputNumber = values(1);
    end
end

