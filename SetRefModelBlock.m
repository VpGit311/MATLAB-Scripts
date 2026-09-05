%% -----------------------Info--------------------------
% Developed Using Matlab2022b
% Updated Author : Vishal Patil
% Date: 9-05-2023
% DESCRIPTION:
% This is to rename the files
%%--------------------------*---------------------------


% function SetRefModelBlock()
TestCases=Your_Test_FrameName.testCases;
ModelName= 'Default_Ref_Model_Name.slx';

for i=1:length(TestCases)
    TestCase=TestCases{i,2};
    open_system(TestCase);
    blk=find_system(bdroot,'FindAll','on','BlockType','ModelReference');
    set_param(blk,'ModelFile',ModelName);
    save_system(TestCase);
    close_system(TestCase);
end
% end


