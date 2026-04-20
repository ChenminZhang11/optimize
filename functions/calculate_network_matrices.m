function [B_struct, GSF_matrix] = calculate_network_matrices(params)
    % 计算B系数矩阵和发电转移分布因子矩阵
    
    N_G = params.N_G;
    N_line = length(params.line_limit);
    Pg_nodes = params.Pg_nodes;
    
    % 简化的B系数计算 (基于直流潮流近似)
    % 实际应用中应根据网络参数精确计算
    % 这里使用近似值演示
    
    % B系数矩阵 (N_G×N_G)
    % 对角线元素通常为正，非对角线表示机组间的网损耦合
    B_diag = [0.0015; 0.0012; 0.0018; 0.0021; 0.0013; 0.0016];
    B_off = 0.0001;  % 非对角线元素较小
    
    % 创建结构体存储B系数相关矩阵
    B_struct = struct();
    B_struct.B = B_off * ones(N_G, N_G) + diag(B_diag - B_off);
    B_struct.B0 = -0.005 * ones(N_G, 1);
    B_struct.B00 = 0.004;
    
    % 发电转移分布因子(GSF)矩阵
    % GSF(l,i): 线路l对机组i出力的灵敏度
    % 简化计算：基于节点电气距离
    
    GSF_matrix = zeros(N_line, N_G);
    
    % 机组节点位置
    gen_nodes = params.Pg_nodes;
    
    % 计算电气距离（简化）
    for l = 1:N_line
        from_node = params.line_from(l);
        to_node = params.line_to(l);
        
        for i = 1:N_G
            gen_node = gen_nodes(i);
            
            % 简化的GSF计算：与电气距离成反比
            % 实际应根据网络参数精确计算
            dist_from = abs(gen_node - from_node);
            dist_to = abs(gen_node - to_node);
            
            if gen_node == from_node
                GSF_matrix(l, i) = 0.8;
            elseif gen_node == to_node
                GSF_matrix(l, i) = -0.8;
            else
                % 距离越远，影响越小
                min_dist = min(dist_from, dist_to);
                if min_dist <= 3
                    GSF_matrix(l, i) = 0.3 / min_dist;
                else
                    GSF_matrix(l, i) = 0.1 / min_dist;
                end
            end
        end
    end
    
    % 归一化，使每行的GSF和为0 (满足功率平衡)
    for l = 1:N_line
        row_sum = sum(GSF_matrix(l, :));
        GSF_matrix(l, :) = GSF_matrix(l, :) - row_sum/N_G;
    end
    
    fprintf('网络矩阵计算完成\n');
    fprintf('B系数矩阵: %d×%d, GSF矩阵: %d×%d\n', ...
            N_G, N_G, N_line, N_G);
end