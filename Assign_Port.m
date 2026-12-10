%% -----------------------Info--------------------------
% Developed Using Matlab2025sb
% Updated Author : Vishal patil
% Date: 07-12-2026
% DESCRIPTION:
% This script will verify the synchronization between Model and DD
%--------------------------*---------------------------
%% use unction assignTLPortVariables


%% Generic TargetLink port-to-DD assignment runner
% Edit only the settings below, then run this file.
% The function assignTLPortVariables.m must be on the MATLAB path or in
% the same folder as this script.

modelName = 'Retraction_model';
% Search from /Pool so Find scans variables in every nested folder,
% including /Pool/Variables/CL_Retraction and its subfolders.
ddRoot = '/Pool';
% Apply successful matches to the TargetLink ports.
dryRun = false;
% Empty prefix: try exact match first, then prefix/core-name matching.
ddPrefix = '';
reportFolder = fileparts(mfilename('fullpath'));
reportFileName = [modelName '_TL_Port_DD_Report.xlsx'];

% The function call is intentionally kept in this same script so the
% complete configuration and execution are in one place.
report = assignTLPortVariables( ...
    modelName, ...
    'DDRoot', ddRoot, ...
    'DryRun', dryRun, ...
    'DDPrefix', ddPrefix, ...
    'ReportFolder', reportFolder, ...
    'ReportFileName', reportFileName, ...
    'TLInportMaskType', 'TL_Inport', ...
    'TLOutportMaskType', 'TL_Outport', ...
    'TLVariableProperties', {'output.variable','output(1).variable'});

disp(report);