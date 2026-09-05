%% -----------------------Info--------------------------
% Developed Using Matlab2022b
% Updated Author : Vishal Patil
% Date: 9-05-2023
% DESCRIPTION:
% This script is to change the signalbilder signal value
%%--------------------------*---------------------------
%%
% ModDir='Define Model Input Stimulation./Signal Builder SignalBuilderName';
Sigbillabel='SignalBuilderName';
Sigbillabel2='Signal Builder';
Sigbillabel3='TestInput';
Sigbillabel4='Model Input'
Ref_Signame='signal_Name';

Old_Value=[1 2 3 4 5 6 7 8];
New_Value=[8 7 6 3 4 5 2 1];
New_Data=[];

% date= datestr(now, 'dd_mm_yyyy_HH_MM');
FileName=strcat('TestCasesIgnored','.txt');
fp = fopen(FileName,'w');

for n=1:length(Your_TestFrame_Name.testCases)
    % for m=1:length(testcase)
    TestCase=Your_TestFrame_Name.testCases{n,2};
    %     TestCase=testcase{m};
    open_system(TestCase);
    Sigblk=find_system(bdroot,'MaskType','Sigbuilder block');
    
    for k=1:length(Sigblk)
        if (contains(Sigblk(k),Sigbillabel) || contains(Sigblk(k),Sigbillabel2) || contains(Sigblk(k),Sigbillabel3) || contains(Sigblk(k),Sigbillabel4))
            [time, data, signames] = signalbuilder(Sigblk{k});
            if length(signames) == 1 && contains(signames{1},Ref_Signame)
                Old_Data = data;
                New_Data=findnreplace(Old_Value,New_Value,Old_Data);
                signalbuilder(Sigblk{k}, 'set', signames{1}, 1, time, New_Data);
            else
                for l=1:length(signames)
                    if contains(signames{l},Ref_Signame)
                        size_data=size(data);
                        Old_Data=data{l};
                        New_Data=findnreplace(Old_Value,New_Value,Old_Data);
                        signalbuilder(Sigblk{k}, 'set', signames{l}, 1, time{l}, New_Data);
                    end
                end
            end
            save_system(TestCase);
        end
    end
    
    try
        close_system(TestCase);
    catch
        bdclose('all');
        fprintf(fp,'%s \n',TestCase);
    end

end
fclose(fp);
%%
function New_Data=findnreplace(Old_Value,New_Value,Old_Data)
New_Data = Old_Data;
for aa=1:length(Old_Value)
    for bb=1:length(Old_Data)
        if Old_Value(aa)== Old_Data(bb)
            New_Data(bb) = New_Value(aa);
        end
    end
end
end