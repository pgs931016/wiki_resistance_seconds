차clc; clear; close all

%% 경로(10s,1s,ocv) 
base_folder = ...
'G:\공유 드라이브\BSL_Data4 (1)\HNE_RPT_@50,70_251214_9\0degC_Processed_겸손\0degC_겸손_Processed\OCV';

save_path = base_folder;

%% 출력 전압값 설정
Vmax = 4.3;
Vmin = 2.5;

%% 파일 경로 설정
files_10s = dir(fullfile(base_folder,'*10s*.mat'));
files_1s  = dir(fullfile(base_folder,'*1s*.mat'));
files_ocv = dir(fullfile(base_folder,'*OCV.mat'));

%% OCV_map (cellID → [OCV50 OCV70]) 
ocv_map = containers.Map;

for i = 1:numel(files_ocv)

    S = load(fullfile(base_folder, files_ocv(i).name));
    if ~isfield(S,'OCV_tbl')
        continue
    end

    T = S.OCV_tbl;

    parts  = split(files_ocv(i).name,'_');
    cellID = string(parts(end-3));

    OCV50 = T.OCV(T.SOC == 50);
    OCV70 = T.OCV(T.SOC == 70);

    if isempty(OCV50) || isempty(OCV70)
        warning('OCV missing SOC 50/70: %s', cellID)
        continue
    end

    ocv_map(cellID) = [OCV50, OCV70];
end

%% 1s DCIR 정리
R1s_map = containers.Map;

for i = 1:numel(files_1s)

    S = load(fullfile(base_folder, files_1s(i).name));
    if ~isfield(S,'out_tbl')
        continue
    end

    T1 = S.out_tbl;

    for k = 1:height(T1)

        key = sprintf('%s_%d_%.2f_%s', ...
            string(T1.cellID{k}), ...
            T1.SOC(k), ...
            T1.C_rate(k), ...
            string(T1.direction(k)));

        R1s_map(key) = T1.R_mOhm(k);
    end
end

%% 10s 기준 Power 계산
OUT = table();

for fi = 1:numel(files_10s)

    S = load(fullfile(base_folder, files_10s(fi).name));

    T = S.out_tbl;

    for i = 1:height(T)

        %% 10s table 파라미터 추출
        SOC_now  = T.SOC(i);
        C_now    = T.C_rate(i);
        dir_now  = string(T.direction(i));
        R10_mOhm = T.R_mOhm(i);
        R10      = R10_mOhm / 1000;

        cellID = string(T.cellID{i});
        fname  = string(T.file{i});

        %% OCV (SOC 기준) 매칭
        if ~isKey(ocv_map, cellID)
            warning('OCV missing: %s', cellID)
            continue
        end

        OCV_pair = ocv_map(cellID);

        if SOC_now == 50
            OCV = OCV_pair(1);
        elseif SOC_now == 70
            OCV = OCV_pair(2);
        else
            continue
        end

        %% Power 계산 (10s 기준)
        if dir_now == "chg"
            P = ((Vmax - OCV) / R10) * Vmax;
        else
            P = ((OCV - Vmin) / R10) * Vmin;
        end

        %% 1s DCIR 매칭 
        key = sprintf('%s_%d_%.2f_%s', ...
            cellID, SOC_now, C_now, dir_now);

        if isKey(R1s_map, key)
            R1_mOhm = R1s_map(key);
        else
            R1_mOhm = NaN;
        end

        %% 결과 저장
        OUT = [OUT;
            table( ...
                SOC_now, ...
                C_now, ...
                dir_now, ...
                R10_mOhm, ...
                R1_mOhm, ...
                OCV, ...
                P, ...
                cellID, ...
                fname, ...
                'VariableNames', ...
                {'SOC','C_rate','direction', ...
                 'R_mOhm_10s','R_mOhm_1s', ...
                 'OCV','Power_W','cellID','file'})];
    end
end

%% 저장
save(fullfile(save_path,'Power.mat'),'OUT')
writetable(OUT, fullfile(save_path,'Power.csv'))

disp('Power 계산 완료 (Power, 1s DCIR 병합)')
