clear; clc; close all

%% 경로(data_folder/data, ocv_folder/ocv)
data_folder = ...
'G:\공유 드라이브\BSL_Data4 (1)\HNE_RPT_@50,70_251214_9\0degC_Processed_겸손\0degC_겸손_Processed';

ocv_folder = ...
'G:\공유 드라이브\BSL_Data4 (1)\HNE_RPT_@50,70_251214_9\0degC_Processed_겸손\0degC_겸손_Processed\OCV';

save_path = ocv_folder;

if ~exist(save_path,'dir')
    mkdir(save_path)
end

%% 설정
C_list = [0.5 1 1.5 2 2.5];
C_tol  = 0.05; %전류 허용오차
I_1C   = 55.6;

t_target = 9.9; %10초 저항
dt_tol   = 0.1; %시간허용오차

%% 파일 경로
data_files = dir(fullfile(data_folder,'*.mat'));
ocv_files  = dir(fullfile(ocv_folder,'*OCV.mat'));

%% 결과 저장
SOC_all    = [];
C_all      = [];
R_all      = [];
dir_all    = {};
file_all   = {};
cellID_all = {};   


%% data load 
for fi = 1:numel(data_files)

    
    data_name = data_files(fi).name;
    Sd = load(fullfile(data_folder, data_name));

    if ~isfield(Sd,'data')
        continue
    end
    data = Sd.data;

    %% cell ID (end-2)
    parts  = split(data_name,'_');
    cellID = parts(end-2);

    %% OCV 파일 매칭
    ocv_match = [];
    for k = 1:numel(ocv_files)
        if contains(ocv_files(k).name, cellID)
            ocv_match = ocv_files(k).name;
            break
        end
    end

    if isempty(ocv_match)
        warning('%s : OCV file not found', data_name)
        continue
    end

    %%  OCV 로드 
    S = load(fullfile(ocv_folder, ocv_match));
    OCV_T = S.OCV_tbl;

    OCV50 = OCV_T.OCV(OCV_T.SOC == 50);
    OCV70 = OCV_T.OCV(OCV_T.SOC == 70);

    %% pulse 카운트
    pulse_cnt = 0;

    %% data loop
    for k = 1:numel(data)

        V = data(k).V;
        I = data(k).I;
        t = data(k).t;


        %%  C-rate 계산
        I_mean = mean(I);
        C_est  = abs(I_mean) / I_1C;

        if ~any(abs(C_est - C_list) <= C_list * C_tol)
            continue
        end

        [~, idxC] = min(abs(C_est - C_list));
        C_now = C_list(idxC);

        %% 9.9초 인덱스
        t_rel = t - t(1);
        idx_t = find(t_rel >= t_target, 1);

        if isempty(idx_t)
        idx_t = find(t_rel >= (t_target - 0.1), 1);
        end

        I_step = abs(I(1));


        %% pulse 카운트 
        pulse_cnt = pulse_cnt + 1;

        if pulse_cnt <= 10
            SOC_now = 50;
            OCV_now = OCV50;
        elseif pulse_cnt <= 20
            SOC_now = 70;
            OCV_now = OCV70;
        else
            break
        end

        %%  DCIR 계산 
        V_99 = V(idx_t);
        R = abs((OCV_now - V_99) / I_step);

        %% direction = type 
        dir_now = string(data(k).type);   % ← 핵심 수정

        %% 저장 
        SOC_all(end+1,1)  = SOC_now;
        C_all(end+1,1)    = C_now;
        R_all(end+1,1)    = R;
        dir_all{end+1,1}  = dir_now;
        file_all{end+1,1} = data_name;
        cellID_all{end+1,1}  = cellID;
    end
end

%% 결과 테이블
out_tbl = table( ...
    SOC_all, ...
    C_all, ...
    string(dir_all), ...
    1e3 * R_all, ...
    string(cellID_all), ...   
    string(file_all), ...
    'VariableNames', ...
    {'SOC','C_rate','direction','R_mOhm','cellID','file'} );

save(fullfile(save_path,'SOC_R_10s.mat'),'out_tbl')

disp('=== DCIR extraction completed (direction = data.type) ===')
