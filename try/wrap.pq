let
  Val = (v) => if v = null then null
    else if v is text or v is logical then v
    else if v is number then (if Number.IsNaN(v) then [k = "number", v = "NaN"] else if v = Number.PositiveInfinity then [k = "number", v = "Infinity"] else if v = Number.NegativeInfinity then [k = "number", v = "-Infinity"] else v)
    else if v is date then [k = "date", v = Date.ToText(v, "yyyy-MM-dd")]
    else if v is table then [k = "table", v = Table.RowCount(v), c = Table.ColumnNames(v)]
    else if v is list then [k = "list", v = List.Transform(v, @Val)]
    else if v is record then [k = "record", n = Record.FieldNames(v), v = List.Transform(Record.FieldNames(v), (f) => @Get(v, f))]
    else [k = "other", v = try Text.From(v) otherwise "?"],
  Get = (r, f) => let t = try @Val(Record.Field(r, f)) in if t[HasError] then [k = "error", v = t[Error][Message]] else t[Value],
  Out = (v) => if v is table then [cols = Table.ColumnNames(v), rows = List.Transform(Table.ToRecords(v), (r) => List.Transform(Table.ColumnNames(v), (f) => Get(r, f)))] else [value = Val(v)],
  Run = (q) => let t = try Text.FromBinary(Json.FromValue(Out(Expression.Evaluate(q, #shared)))) in if t[HasError] then Text.FromBinary(Json.FromValue([stop = t[Error][Message], reason = t[Error][Reason]])) else t[Value],
  Q = {LIST}
in
  #table(type table [r = text], List.Transform(Q, (q) => {Run(q)}))
