%% -----------------------Info--------------------------
% Developed Using Matlab2022b
% Updated Author : Vishal Patil
% Date: 9-05-2023
% DESCRIPTION:
% This script is to simulation time blocks init call back function
%% --------------------------*---------------------------

FileName=strcat('TestCasesIgnored','.txt');
fp = fopen(FileName,'w');
TestCases=Your_Model_Name.testCases;
str='Set simulation StopTime.';
str1='Set Simulation StopTime.';
% STR="set_param(bdroot, 'StopTime', get_param(gcb, 'stopTime'));";
NEW_STR="set_param(Your_Model_Name.rootModel, 'StopTime', get_param(gcb, 'stopTime'));";

for m=1:length(TestCases)
    Testcase=TestCases{m,2};
    open_system(Testcase);
    % libdata = libinfo(Testcase);
    simblks=find_system(bdroot,'FindAll','on','FollowLinks','on','BlockType','SubSystem');
    simblk=get_param(simblks,'MaskDescription');
    for n=1:length(simblk)
        if strcmp(str,simblk{n})
            if strcmp(get_param(simblks(n),'LinkStatus'),'resolved')
                %                 set_param(simblks(n),'LinkStatus','inactive')
            else
                set_param(simblks(n),'InitFcn',NEW_STR);
                set_param(simblks(n),'LinkStatus','propagate');
            end
        elseif strcmp(str1,simblk{n})
            if strcmp(get_param(simblks(n),'LinkStatus'),'resolved')
                %                 set_param(simblks(n),'LinkStatus','inactive')
            else
                set_param(simblks(n),'InitFcn',NEW_STR);
                set_param(simblks(n),'LinkStatus','resolved');
            end
        end
    end
    try
        save_system(Testcase);
        close_system(Testcase);
    catch
        fprintf(fp,'%s \n',Testcase);
        bdclose('all');
    end
end
fclose(fp);