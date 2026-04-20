function merged = merge_structs(struct1, struct2)
    % 合并两个结构体
    merged = struct1;
    fields = fieldnames(struct2);
    for i = 1:length(fields)
        merged.(fields{i}) = struct2.(fields{i});
    end
end