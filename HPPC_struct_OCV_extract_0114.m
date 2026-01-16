clc; clear; close all;

%% 경로
data_folder = ...
"G:\공유 드라이브\BSL_Data4 (1)\HNE_RPT_@50,70_251214_9\35degC_Processed_겸손\35degC_겸손";

splitPath = split(data_folder, filesep);
idx = find(strcmp('35degC_겸손', splitPath), 1);
splitPath{idx} = '35degC_겸손_Processed';
save_path = strjoin(splitPath, filesep);

if ~exist(save_path,'dir')
    mkdir(save_path)
end

%% 조건 설정
rest_target = 1800;      % 목표 rest 시간
time_tol    = 200;       % 허용 오차 시간
I_tol       = 0.01;      % rest 판별용 전류 허용오차(A)

%% 파일 목록 
files = dir(fullfile(data_folder,'*.mat'));

%% 루프
for f = 1:length(files)

    load(fullfile(data_folder, files(f).name))   % data 로드
    [~, filename, ~] = fileparts(files(f).name);

    rest_idx = [];

    %% rest step 탐색
    for k = 1:length(data)

        if data(k).type ~= 'R'
            continue
        end

        %% rest 시간
        rest_time = data(k).t(end) - data(k).t(1);

        %% 평균 전류
        I_mean = mean(data(k).I);

        if abs(rest_time - rest_target) <= time_tol && ...
           abs(I_mean) < I_tol

            rest_idx(end+1) = k; 
        end
    end

    %% rest step 검증
    if length(rest_idx) < 2
        warning('%s : rest 2h step 부족 (%d개)', filename, length(rest_idx));
        continue
    end

    %% SOC 50 / 70 OCV 추출 
    idx_50 = rest_idx(2);
    idx_70 = rest_idx(3);

    rest50_step = data(idx_50);
    rest70_step = data(idx_70);

    OCV_50 = rest50_step.V(end);
    OCV_70 = rest70_step.V(end);

    %% 결과 테이블
    OCV_tbl = table( ...
        [50; 70], ...
        [OCV_50; OCV_70], ...
        'VariableNames', {'SOC', 'OCV'} );

    %% 저장 
    save(fullfile(save_path, [filename '_OCV.mat']), ...
        'OCV_50','OCV_70', ...
        'rest50_step','rest70_step', ...
        'OCV_tbl');

    fprintf('%s : OCV 추출 완료 (%.4f V, %.4f V)\n', ...
        filename, OCV_50, OCV_70);

end

disp('=== SOC 50 / 70 OCV 추출 전체 완료 ===');
