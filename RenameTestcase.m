%% -----------------------Info--------------------------
% Developed Using Matlab2022b
% Updated Author : Vishal Patil
% Date: 9-05-2023
% DESCRIPTION:
% This is to rename the files
%%--------------------------*---------------------------

% for n=1:length(TestCases)
for n=1:length(Your_Test_FrameName.testCases)
    TestCase=Your_Test_FrameName.testCases{n,2};
%     TestCase=(testcase{n

    NewTestCaseName = regexprep(TestCase,'Name_Name','Old_Name');
    NewTestCaseName = strcat(fileparts(which(TestCase)),'\',NewTestCaseName);
 
    TestCase=which(TestCase);

    movefile(TestCase,NewTestCaseName);
end