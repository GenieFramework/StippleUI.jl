module Tables

import Tables as TablesInterface
using Stipple, StippleUI, StippleUI.API
import ..Genie.Renderer.Html: HTMLString, normal_element, table, template, register_normal_element

export Column, DataTablePagination, DataTableOptions, DataTable, DataTableSelection, DataTableWithSelection, rowselection, selectrows!
export cell_template, qtd, qtr, qth, diagonal_headers, js_diagonal_headers
export add_table_info, relabel!

register_normal_element("q__table", context = @__MODULE__)

const ID = "__id"
const DATAKEY = "rows"
const DataTableSelection = Vector{Dict{String, Any}}

struct2dict(s::T) where T = OrderedDict{Symbol, Any}(zip(fieldnames(T), getfield.(Ref(s), fieldnames(T))))

#===#

Base.@kwdef mutable struct Column
  name::String
  required::Bool = false
  label::String = name
  align::Symbol = :left
  field::String = name
  sortable::Bool = true
end

"""
    Column(name::String, args...)

----------
### Examples
----------

```julia-repl
julia> Column("x2", align = :right)
```

----------
### Arguments
----------

* `required::Bool` - if we use `visiblecolumns`, this col will always be visible
* `label::String` - label for header
* `align::Symbol` - alignment for cell
* `field::String` - row Object property to determine value for this column ex. `name`
* `sortable::Bool` - tell `table` you want this column sortable

"""
function Column(name::String; args...)
  Column(name = name; args...)
end

function Column(names::Vector{String}) :: Vector{Column}
  Column[Column(name) for name in names]
end

function Base.Symbol(v::Vector{Column}) :: Vector{Symbol}
  [Symbol(c.name) for c in v]
end

"""
    DataTablePagination(sort_by::Symbol, descending::Bool, page::Int, rows_per_page::Int)

----------
### Examples
----------

```julia-repl
julia> DataTablePagination(rows_per_page=50)
```
"""
Base.@kwdef mutable struct DataTablePagination
  sort_by::Symbol = :desc
  descending::Bool = false
  page::Int = 1
  rows_per_page::Int = 10
  rows_number::Union{Int,Nothing} = nothing
  _filter::AbstractString = "" # keep track of filter value for improving performance
end

"""
    DataTableOptions(addid::Bool, idcolumn::String, columns::Union{Vector{Column},Nothing}, columnspecs::Dict{Union{String, Regex}, Dict{Symbol, Any}})

----------
### Examples
----------

```julia-repl
julia> DataTableOptions(columns = [Column("x1"), Column("x2", align = :right)])
```

### Columnspecs

Usage for formating columns

```julia-repl
julia> import Stipple.opts
julia> df = DataFrame(a = sin.(-π:π/10:π), b = cos.(-π:π/10:π), c = string.(rand(21)))
julia> dt = DataTable(df)
julia> dt.opts.columnspecs[r"^(a|b)\$"] = opts(format = jsfunction(raw"(val, row) => `\${100*val.toFixed(3)}%`"))
julia> model.table[] = dt
```
"""
Base.@kwdef mutable struct DataTableOptions
  addid::Bool = false
  idcolumn::String = "ID"
  columns::Union{Vector{Column},Nothing} = nothing
  columnspecs::Dict{Union{String, Regex}, Dict{Symbol, Any}} = Dict()
end


mutable struct DataTable{T}
  data::T
  opts::DataTableOptions
end

"""
    DataTable(data::T, opts::DataTableOptions)

----------
### Examples
----------

```julia-repl
julia> df = DataFrame(a = sin.(-π:π/10:π), b = cos.(-π:π/10:π), c = string.(rand(21)))
julia> dt = DataTable(df)

or

julia> using TypedTables
julia> t = Table(a = [1, 2, 3], b = [2.0, 4.0, 6.0])
julia> dt = DataTable(t)

or

julia> using Tables
julia> Tables.table([1 2 3; 3 4 5], header = ["a", "b", "c"])
julia> dt = DataTable(t1)
```
"""
function DataTable(data::T) where {T}
  DataTable{T}(data, DataTableOptions())
end

function DataTable{T}() where {T}
  DataTable{T}(T(), DataTableOptions())
end

#===#
function active_columns(t::T)::Vector{Column} where {T<:DataTable}
  col_names = TablesInterface.columnnames(t.data)
  t.opts.columns !== nothing ?
    filter(c -> Symbol(c.name) in col_names, t.opts.columns) :
      [Column(string(name), sortable = true, label = string(name)) for name in col_names]
end

"""
    columns(t::T)::Vector{Column} where {T<:DataTable}

```julia-repl
julia> columns = [Column("x1"), Column("x2", align = :right)]
```
"""
function columns(t::T)::Vector{<:Union{Column, Dict}} where {T<:DataTable}
  columns = active_columns(t) |> copy

  if t.opts.addid
    pushfirst!(columns, Column(t.opts.idcolumn, true, t.opts.idcolumn, :right, t.opts.idcolumn, true))
  end

  if isempty(t.opts.columnspecs)
    columns
  else
    coldicts = Dict{Symbol, Any}[]
    for col in columns
      coldict = struct2dict(col)
      for (k, v) in t.opts.columnspecs
        occursin(k isa String ? Regex("^$k\$") : k, col.name) && merge!(coldict, v)
      end
      push!(coldicts, coldict)
    end
    coldicts
  end
end

function rows(t::T)::Vector{OrderedDict{String,Any}} where {T<:DataTable}
  rows = OrderedDict{String,Any}[]

  col_names = active_columns(t)
  for (count, row) in enumerate(TablesInterface.rows(t.data))
    r = OrderedDict{String, Any}()

    if t.opts.addid
      r[t.opts.idcolumn] = count
    end

    r[ID] = count
    for column in col_names
      r[column.name] = row[Symbol(column.name)]
    end

    push!(rows, r)
  end

  rows
end

function data(t::T; datakey = DATAKEY, columnskey = "columns")::Dict{String,Any} where {T<:DataTable}
  OrderedDict(
    columnskey  => columns(t),
    datakey     => rows(t),
  )
end


"""
    cell_template(;
        edit::Union{Bool, Integer, AbstractString, Vector{<:AbstractString}, Vector{<:Integer}} = false,
        columns::Union{Nothing, Bool, AbstractString, Vector{<:AbstractString}} = nothing,
        class::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
        style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
        inner_class::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
        inner_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
        type::Union{Nothing,Symbol,AbstractString,Vector} = nothing,
        ref_table::Union{Nothing,Symbol} = nothing,
        ref_rows::Union{Nothing,Symbol} = nothing, # alternative way of referencing table data
        change_class::Union{Nothing,AbstractString,AbstractDict,Vector} = "text-red ",
        change_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
        change_inner_class::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
        change_inner_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
        format::Union{Function, AbstractString} = "{{ props.value }}", # or (x) -> "{{ \$x.value }}"

        rowkey::String = ID,
        kwargs...)

Create a cell template by passing `class` and `style` for styling and an `edit`-attribute for determining whether a cell can be edited.
Furthermore the columns to be styled and/or edited can be specified via the `edit` and `columns` attributes.
The attribute `type` determines the type of input and can be a vector, which is cycled when iterating the editable columns.
A single cell template to a table can be defined by forwarding (almost) the same keywords to `table()`. The only slight modification is that the`
keyowrds `style` and `class` `type` are replaced by `cell_style` and `cell_class` `cell_type` in order not to interfere with the tables class and style.

Two locations can be addressed by `class` and `style`
- the full cell (td-element)
- the inner element (div/input)

If a cell is editable, a reference table can be specified to monitor, whether a cell has been modified. For modified cells a separate set of class and style can be specified.

### Table of format specifiers
| Name                    | Description                  |
|-------------------------|------------------------------|
| `cell` and `style`      | full cell (td)               |
| `inner_class` and `inner_style` | inner cell (div/input) |
| `change_class` and `change_style` | modified full cell (td) |
| `change_inner_class` and `change_inner_style` | modified inner cell (div/input) |
Note that some formatting attributes cannot be changed by setting a class because some other css classes have higher precedence. Use the style attribute in such cases.

### Table of column specifiers
| edit           | columns                  | Description                                                                                    |
|----------------|--------------------------|------------------------------------------------------------------------------------------------|
| `true`/`false` |           -              | all cells                                                                                      |
| `true`/`false` | `"<column name>"` or `["<column name>", "<column name 2>", ...]` | specific columns, all of them editable or non-editable |
| `"<column name>"` or `["<column name 1>", "<column name 2>", ...]` | -            | specific columns, all of them editable                 |
| `"<column name>"` or `["<column name 1>", "<column name 2>", ...]` | ""           | specific columns editable, all others non-editable     |
| `"<edit column>"` or `["<edit column 1>", "<edit column 2>", ...]` | `"<column name>"` or `["<column name 1>", "<column name 2>", ...]`    | specific editable and non-editable columns |

### Example 1
All cells styled identically, column "name" editable, changing to indigo when a cell is modified
```julia

cell_template(edit = "name", ref_table = :ref_table, columns = "",
    cell_class = "text-blue-10 bg-blue-1",
    change_class = "text-indigo-10 bg-indigo-1"
)
```
### Example 2
Application of three templates to a table
```julia
df = DataFrame(name = ["Panda", "Lily"], email = ["panda@chihuahua.com", "lily@merckgroup.com"], age = ["", ""])

ui() = table(:table, cell_class = "text-blue-10 bg-blue-2",
    # column "name" blue but editable, with the inner cell highlighted and slightly padded, changing to indigo, if modified
    cell_template(edit = "email", ref_table = :ref_table,
        class = "text-blue-10 bg-blue-1", inner_class = "q-px-sm bg-blue-2",
        change_class = "bg-indigo-1", change_inner_class = "q-px-sm bg-indigo-2 text-indigo-10"
    ),
    # column "age" red (hint for entry to be filled), changing to green if filled)
    cell_template(edit = "age", type = "number", ref_table = :ref_table,
        class = "bg-red-1", inner_class = "q-px-sm bg-red-2",
        change_class = "bg-green-1", change_inner_class = "q-px-sm bg-green-2 text-green-8"
    )
)
```
Note that the general template for all cells is achieved via keyword forwarding from `table()`.

### Example 3
```julia
ui() = table(:table, edit = ["name", "email", "age"], cell_type = ["text", "text", "number"])
```
"""
function cell_template(;
  edit::Union{Bool, Integer, AbstractString, Vector{<:AbstractString}, Vector{<:Integer}} = false,
  columns::Union{Nothing, Bool, AbstractString, Vector{<:AbstractString}} = nothing,
  class::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
  style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
  inner_class::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
  inner_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
  type::Union{Nothing,Symbol,AbstractString,Vector} = nothing,
  ref_table::Union{Nothing,Symbol} = nothing,
  ref_rows::Union{Nothing,Symbol} = nothing,
  change_class::Union{Nothing,AbstractString,AbstractDict,Vector} = "text-red ",
  change_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
  change_inner_class::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
  change_inner_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
  format::Union{Function, AbstractString} = "{{ props.value }}",
  rowkey::String = ID,
  kwargs...)

  # filter kwargs that start with 'inner_' to forward them to the inner div or input element
  inner_kwargs, kwargs = filter_kwargs(kwargs) do p
    startswith(String(p[1]), "inner_") ? Symbol(String(p[1])[7:end]) => p[2] : nothing
  end

  columns isa Vector || columns === nothing || (columns = [columns])
  if edit isa Bool
    # `columns` decides on which columns should be editable
    # 
    columns === nothing && (columns = [""])
    if edit
      edit_columns = columns
      columns = String[]
    else
      edit_columns = String[]
    end
  else
    # `edit` decides on which columns should be editable and `columns` decides on which columns should be non-editable
    columns === nothing && (columns = String[])
    edit_columns = edit isa Vector ? edit : [edit]
  end

  cell_templates = ParsedHTMLString[]
  div_style = "display: flex; align-items: center; height: 100%"#; padding-top: 11px; padding-bottom: 2px"
  inner_style = inner_style === nothing ? div_style : [div_style, inner_style]
  inner_class === nothing && (inner_class = "")
  for column in columns
    slotname = isempty(column) ? "body-cell" : "body-cell-$column"
    t = template("", "v-slot:$slotname=\"props\"", [
      td(props = :props,
        htmldiv(format isa Function ? format("props") : format; class = inner_class, style = inner_style, inner_kwargs...);
        class, style, kwargs...
      )
    ])
    push!(cell_templates, t)
  end 

  isempty(edit_columns) && return cell_templates

  # set change_class to nothing if change_style is set and change_class has not been set explicitly
  if change_class == "text-red "
      change_class = change_style === nothing ? "text-red" : nothing
  end
  
  # in contrast to `props.value` `props.row[props.col.name]` can be written to
  value = "props.row[props.col.name]"
  # ref_rows are calculated from ref_table, if not defined explicitly
  ref_rows === nothing && ref_table !== nothing && (ref_rows = "$ref_table.$DATAKEY")
  # in the reference table we first need to find the correct row
  ref_value = "(x=>{const row = $ref_rows.find(x=>x.$rowkey==props.key); return (row == undefined) ? undefined : row[props.col.name]})()"

  # define a js expression that indicates whether a change happened
  changed = "($value != $ref_value)"

  if ref_rows !== nothing && change_class !== nothing && !isempty(change_class)
    class === nothing && (class = "")
    class = [JSONText("""$changed ? "$change_class" : "$class\"""")]
  end
  if class !== nothing && isempty(class)
      class = nothing
  end
  if ref_rows !== nothing && change_inner_class !== nothing && !isempty(change_inner_class)
    inner_class === nothing && (inner_class = "")
    inner_class = [JSONText("""$changed ? "$change_inner_class" : "$inner_class\"""")]
  end
  if inner_class !== nothing && isempty(inner_class)
    inner_class = nothing
  end
  
  # add standard settings from stipplecore.css
  table_style = Dict("font-weight" => 400, "font-size" => "0.9rem", "padding-top" => 0, "padding-bottom" => 0)
  inner_style = inner_style === nothing ? table_style : [table_style, inner_style]
  
  # add custom style for changed entries
  if ref_rows !== nothing && change_style !== nothing
    change_style_js = json(render(change_style))
    style = Stipple.Layout.append_class(style, JSONText("$changed ? $change_style_js : {}"))
  end

  if ref_rows !== nothing && change_inner_style !== nothing
    change_inner_style_js = json(render(change_inner_style))
    inner_style = Stipple.Layout.append_class(style, JSONText("$changed ? $change_inner_style_js : {}"))
  end

  n = type isa Vector ? length(type) : 1
  for (index, column) in enumerate(edit_columns)
    typ = type isa Vector ? type[(index - 1) % n + 1] : type
    qinput = "$typ" == "number" ? numberfield : textfield
    slotname = isempty(column) ? "body-cell" : "body-cell-$column"
    t = template("", "v-slot:$slotname=\"props\"", [
      StippleUI.td(props = :props,
        qinput("", Symbol(value), :dense, :borderless, type = typ,
          input__class = inner_class,
          input__style = inner_style;
          inner_kwargs...
        ); class, style, kwargs...
      )
    ])
    push!(cell_templates, t)
  end

  return cell_templates
end

function filter_kwargs(f::Function, kwargs)
  kwargs = collect(kwargs)
  new_kwargs = f.(kwargs)
  index = new_kwargs .!== nothing
  new_kwargs[index], kwargs[.! index]
end

"""
    diagonal_headers(table::Symbol, degree; height_offset::Number = 0, y_offset::Number = 0, x_offset::Number = 0)

Creates a custom header template for Quasar tables with diagonally rotated column labels.

This function generates a Vue template that rotates table column headers at a specified angle,
which is particularly useful for tables with many columns or long column labels where horizontal
space is limited. The header height is calculated dynamically based on the longest column label.

----------
### Arguments
----------

- `table::Symbol`: The reactive table field name (e.g., `:table`, `:mytable`). This is used to
  access the table's column information for dynamic height calculation.
- `degree`: Rotation angle in degrees (positive = counterclockwise). Common values:
  - `45` for 45° diagonal headers
  - `20-30` for slight diagonal (more readable)
  - `90` for vertical headers
- `height_offset::Number=0`: Additional height padding for the header row (in pixels).
  Use this to add extra space above the rotated labels.
- `y_offset::Number=0`: Vertical offset for label positioning (in pixels).
  Negative values move labels up, positive values move them down.
- `x_offset::Number=0`: Horizontal offset for label positioning (in pixels).
  Adjusts the left-right position of the rotated labels.

----------
### Prerequisites
----------

This function requires a corresponding JavaScript method to calculate header height dynamically
based on the column labels. You must add the following to your Stipple app model:

```julia
@app MyApp begin
    @in table = DataTable(df)
end

# Add the JavaScript method for dynamic height calculation
@methods MyApp js_diagonal_headers()
```

The `js_diagonal_headers()` function provides a default implementation that calculates the
required height based on:
- Maximum label length among all columns
- Rotation angle (passed as parameter)
- Character width estimate (default: 6 pixels per character)
- Character height (default: 20 pixels)

You can customize the height calculation by defining your own `headerHeight` method:

```julia
@methods MyApp js\"\"\"
    headerHeight(table, deg, charWidth = 8, charHeight = 24) {
        if (table.columns && table.columns.length > 0) {
            const maxLength = 2 + Math.max(...table.columns.map(col => (col.label || '').length));
            return Math.ceil(maxLength * charWidth * Math.sin(deg * Math.PI / 180) +
                           charHeight * Math.cos(deg * Math.PI / 180));
        }
        return 60;
    }
\"\"\"
```

----------
### Examples
----------

### Basic usage with 45° rotation:
```julia
@app TableApp begin
    @in table = DataTable(DataFrame(team1 = ["A", "B"], score = [85, 90]))
end

@methods TableApp js_diagonal_headers()

ui() = table(:table, dense = true,
    diagonal_headers(:table, 45)
)
```

### Fine-tuned positioning with offsets:
```julia
ui() = table(:table, dense = true,
    diagonal_headers(:table, 45; height_offset = 20, x_offset = 10, y_offset = -5)
)
```

### Multiple tables with different styles:
```julia
ui() = htmldiv([
    h3("Sales Data"),
    table(:sales_table, dense = true,
        diagonal_headers(:sales_table, 30)
    ),

    h3("Metrics"),
    table(:metrics_table, dense = true,
        diagonal_headers(:metrics_table, 60; height_offset = 10)
    )
])
```

----------
### Returns
----------

A template array containing a single Vue template element for use in Stipple table components.
The template uses the `header-cell` slot to customize each column header's appearance.

----------
### See Also
----------

- [`js_diagonal_headers`](@ref): Default JavaScript implementation for height calculation
- [`Column`](@ref): For defining column properties including labels
- [`table`](@ref): Main table component function
"""
function diagonal_headers(table::Symbol, degree;
  char_width = 6, char_height = 20,
  height_offset::Number = 0, y_offset::Number = 0, x_offset::Number = 0
)
    [template(var"v-slot:header-cell" = "props",
        th(style! = "{height: (headerHeight(this.$table, $degree, $char_width, $char_height) + $height_offset) + 'px', position: 'relative', padding: 0}",
            htmldiv(style! = """{
              position: 'absolute',
              bottom: '5px',
              transform: 'translate($(25 + x_offset)px, $(y_offset)px) rotate(-' + $(degree) + 'deg)',
              transformOrigin: 'left bottom',
              whiteSpace: 'nowrap'
            }""",
              "{{ props.col.label }}"
            )
        )
    )]
end

"""
    js_diagonal_headers()

Returns a JavaScript function definition for calculating diagonal header heights dynamically.

This function provides the default implementation of the `headerHeight(table, deg, charWidth, charHeight)`
JavaScript method required by [`diagonal_headers`](@ref). It calculates the minimum height needed for
the table header row based on the longest column label and the rotation angle.

----------
### Calculation Formula
----------

The height is calculated using trigonometric projection:
```
height = maxLength × charWidth × sin(deg) + charHeight × cos(deg)
```

Where:
- `maxLength`: Number of characters in the longest column label plus 2 (for padding)
- `charWidth`: Width of a single character in pixels (default: 6)
- `charHeight`: Height of the text line in pixels (default: 20)
- `deg`: Rotation angle in degrees
- The sine component accounts for the horizontal text projection when rotated
- The cosine component accounts for the text height projection when rotated

----------
### Function Signature
----------

```javascript
headerHeight(table, deg, charWidth = 6, charHeight = 20)
```

**Parameters:**
- `table`: The reactive table object containing column definitions
- `deg`: Rotation angle in degrees
- `charWidth`: (Optional) Character width in pixels. Adjust for different font sizes.
- `charHeight`: (Optional) Text line height in pixels. Adjust for different fonts or padding.

----------
### Usage
----------

Add this JavaScript method to your Stipple app:

```julia
@app MyApp begin
    @in table = DataTable(df)
end

@methods MyApp js_diagonal_headers()

ui() = table(:table, dense = true,
    diagonal_headers(:table, 45)
)
```

----------
### Customization
----------

If the default calculation doesn't suit your needs (e.g., larger font, different padding),
you can define your own `headerHeight` method with custom parameters:

```julia
# For larger fonts, increase charWidth and charHeight
@methods MyApp js\"\"\"
    headerHeight(table, deg, charWidth = 8, charHeight = 24) {
        if (table.columns && table.columns.length > 0) {
            const maxLength = 2 + Math.max(...table.columns.map(col => (col.label || '').length));
            return Math.ceil(maxLength * charWidth * Math.sin(deg * Math.PI / 180) +
                           charHeight * Math.cos(deg * Math.PI / 180));
        }
        return 60;
    }
\"\"\"
```

Or completely override the calculation logic:

```julia
@methods MyApp js\"\"\"
    headerHeight(table, deg) {
        // Custom logic for specific use case
        const basePadding = 30;
        if (table.columns && table.columns.length > 0) {
            const maxLength = Math.max(...table.columns.map(col => (col.label || '').length));
            return maxLength * 5 + basePadding;
        }
        return 60;
    }
\"\"\"
```

----------
### Returns
----------

A JavaScript string containing the `headerHeight(table, deg, charWidth, charHeight)` function definition,
ready to be included in a Stipple app via the `@methods` macro.

----------
### See Also
----------

- [`diagonal_headers`](@ref): Julia function that uses this JavaScript method
- [`@methods`](@ref): Stipple macro for adding JavaScript methods to reactive models
"""
js_diagonal_headers() = js"""
    headerHeight(table, deg, charWidth = 6, charHeight = 20) {
        if (table.columns && table.columns.length > 0) {
            const maxLength = 2 + Math.max(...table.columns.map(col => (col.label || '').length));
            return Math.ceil(maxLength * charWidth * Math.sin(deg * Math.PI / 180) + charHeight * Math.cos(deg * Math.PI / 180));
        } else {
            return 20
        }
    }
"""

"""
    table(fieldname::Symbol, args...; kwargs...)


----------
### Examples
----------

### Model

```julia-repl
julia> @vars TableModel begin
          data::R{DataTable} = DataTable(DataFrame(rand(100000,2), ["x1", "x2"]), DataTableOptions(columns = [Column("x1"), Column("x2", align = :right)]))
          data_pagination::DataTablePagination = DataTablePagination(rows_per_page=50)
       end
```

### View
```julia-repl
julia> table(:data; pagination=:data_pagination, style="height: 350px;", title="Random numbers")
```
Styling can be achieved by the use of the attributes `cell_class`, `cell_style`, `inner_class`, `inner_style`,
`change_class`, `change_style`, `inner_change_class`, `inner_change_style`.
```julia
ui() = table(:table, edit = ["name", "email", "age"], cell_type = ["text", "text", "number"])

ui() = table(:table, cell_class = "text-blue-10 bg-blue-2")
```
More info on styling and more complex styling can be found under `cell_templates`.

Manual styling can also be applied as follows:
```julia
table(:table, template(@slot(:body-cell, :props), [
  StippleUI.td(
    textfield("", R"props.row[props.col.name]", :dense, :borderless,
      inputstyle = "font-weight: 400; font-size: 0.9rem; padding-top: 0; padding-bottom: 0"
    )
  )
]))
```
Note the use of the `@slot` macro, which is available from Stipple v0.28.7 on. Otherwise use `var"v-slot:body-cell" = "props"`.

Finally, table supports eventhandling upon clicking on a cell. The eventhandlers can be added by the `@on()` macro.
```julia
@event :tableclick begin
    @info event
    notify(__model__, "(row, column, value) clicked: (\$(event["row"]), \$(event["column"]), \$(event["value"]))")
end

# for adding row, column, value, and row_data of the clicked row to the event
ui() = table(:table, "Hello world!", @on(:row__click, :tableclick, :addTableInfo))`
```
If you also need the coordinates of the click, you can add it via

```julia
ui() = table(:table, "Hello world!", @on(:row__click, :tableclick, [:addTableInfo, :addClickInfo]))
```
"""
function table( fieldname::Symbol,
                args...;
                edit::Union{Bool, AbstractString, Vector{<:AbstractString}} = false,
                rowkey::String = ID,
                datakey::String = "$fieldname.$DATAKEY",
                columnskey::String = "$fieldname.columns",
                filter::Union{Symbol,String,Nothing} = nothing,
                selected::Union{Symbol,String,Nothing} = nothing,
                pagination::Union{Symbol,String,Nothing,DataTablePagination} = nothing,
                paginationsync::Union{Symbol,String,Nothing,DataTablePagination} = nothing,
                
                columns::Union{Nothing,Bool,Integer,AbstractString,Vector{<:AbstractString},Vector{<:Integer}} = nothing,
                cell_class::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                cell_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                cell_type::Union{Nothing,Symbol,AbstractString,Vector} = nothing,
                inner_class::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                inner_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                ref_table::Union{Nothing,Symbol} = nothing,
                ref_rows::Union{Nothing,Symbol} = nothing, # alternative way of referencing table data
                change_class::Union{Nothing,AbstractString,AbstractDict,Vector} = "text-red ",
                change_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                change_inner_class::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                change_inner_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                format::Union{Nothing,Function,AbstractString} = nothing,
              
                kwargs...) :: ParsedHTMLString

  if !isa(edit, Bool) || edit || cell_class !== nothing || cell_style !== nothing || format !== nothing
    format === nothing && (format = "{{ props.value }}")
    cell_kwargs, kwargs = filter_kwargs(kwargs) do p
      startswith(String(p[1]), "cell_") ? Symbol(String(p[1])[6:end]) => p[2] : nothing
    end
    inner_kwargs, kwargs = filter_kwargs(kwargs) do p
      startswith(String(p[1]), "inner_") ? p : nothing
    end

    table_template = cell_template(; ref_table, ref_rows, rowkey, 
      edit, columns, class = cell_class, style = cell_style, type = cell_type, inner_class, inner_style,
      change_class, change_style, change_inner_class, change_inner_style, cell_kwargs..., inner_kwargs..., format
    )
    args = [args..., table_template]

  end

  if filter !== nothing && paginationsync !== nothing # by convention, assume paginationsync is used only for server side filtering
    filter_input = [ParsedHTMLString("""
    <template v-slot:top-right>
      <q-input dense debounce="1000" v-model="$filter" placeholder="Search">
        <template v-slot:append>
          <q-icon name="search" />
        </template>
      </q-input>
    </template>
    """)]
    args = [args..., filter_input]
  end

  q__table(args...;
    kw([
      Symbol(":", DATAKEY) => "$datakey",
      Symbol(":columns") => "$columnskey",
      Symbol("row-key") => rowkey,
      :fieldname => fieldname,
      :filter => filter,
      selected === nothing ?  (:selected => nothing) : (Symbol("v-model:selected") => selected),
      :pagination => pagination,
      paginationsync === nothing ?  (:paginationsync => nothing) : (Symbol("v-model:pagination") => paginationsync),
      kwargs...
    ])...
  )
end

function table( fieldname::Symbol,
                ref_table::Union{Nothing,Symbol},
                args...;
                edit::Union{Bool, AbstractString, Vector{<:AbstractString}} = false,
                rowkey::String = ID,
                datakey::String = "$fieldname.$DATAKEY",
                columnskey::String = "$fieldname.columns",
                filter::Union{Symbol,String,Nothing} = nothing,
                paginationsync::Union{Symbol,String,Nothing} = nothing,

                columns::Union{Nothing,Bool,Integer,AbstractString,Vector{<:AbstractString},Vector{<:Integer}} = nothing,
                cell_class::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                cell_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                cell_type::Union{Nothing,Symbol,AbstractString,Vector} = nothing,
                inner_class::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                inner_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                change_class::Union{Nothing,AbstractString,AbstractDict,Vector} = "text-red ",
                change_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                change_inner_class::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                change_inner_style::Union{Nothing,AbstractString,AbstractDict,Vector} = nothing,
                format::Union{Nothing,Function,AbstractString} = nothing,

                kwargs...) :: ParsedHTMLString

  table(fieldname, args...; edit, ref_table, rowkey, datakey, columnskey, filter, paginationsync, columns,
    cell_class, cell_style, cell_type, change_class, change_style, change_inner_class, change_inner_style, format, kwargs...
  )
end

#===#

function Stipple.render(t::T) where {T<:DataTable}
  data(t)
end

function Stipple.render(dtp::DataTablePagination)
  response = Dict(:sortBy => dtp.sort_by, :descending => dtp.descending, :page => dtp.page, :rowsPerPage => dtp.rows_per_page)
  dtp.rows_number !== nothing && setindex!(response, dtp.rows_number, :rowsNumber)

  response
end

Stipple.render(tables::AbstractArray{<:DataTable}) = render.(tables)
Stipple.render(tables::AbstractArray{DataTablePagination}) = render.(tables)

function Stipple.jsrender(t::T, args...) where {T<:DataTable}
    rt = data(t)
    if rt["columns"] !== nothing && eltype(rt["columns"]) <: AbstractDict
      rt["columns"] = [OrderedDict(k => Stipple.jsrender(v) for (k, v) in c) for c in rt["columns"]]
    end
    rt
end

Stipple.jsrender(tables::AbstractArray{<:DataTable}, args...) = [Stipple.jsrender(t, args...) for t in tables]

# function to autogenerate entries for js_mounted to make Tables from Quasar1 compatible with tables from Quasar2
# Background: the field 'data' has been renamed to 'rows' in Quasar 2
# This function autogenerates entries that set the 'data' field of tables to the 'rows' field. As Vue3's mechanism
# for watchers relies on getter and setter functions any get or set operation on 'data' will be reflected in rows
# and the respective watchers will be triggered.
function Stipple.js_created_auto(::Type{M}) where M<:ReactiveModel
  io = IOBuffer()
  for (fieldname, fieldtype) in zip(fieldnames(M), fieldtypes(M))
    if fieldtype <: DataTable || fieldtype <: Reactive{<:DataTable}
      print(io, "\nthis.$fieldname.data = this.$fieldname.rows")
    end
  end
  String(take!(io))
end
Stipple.js_created_auto(::M) where M<:ReactiveModel = Stipple.js_created_auto(M)

function Stipple.js_watch_auto(::Type{M}) where M<:ReactiveModel
  [fieldname => "function() {this.$fieldname.data = this.$fieldname.rows}"
    for (fieldname, fieldtype) in zip(fieldnames(M), fieldtypes(M))
    if fieldtype <: DataTable || fieldtype <: Reactive{<:DataTable}
  ]
end
Stipple.js_watch_auto(::M) where M<:ReactiveModel = Stipple.js_watch_auto(M)

#===#

function Stipple.watch(vue_app_name::String, fieldtype::R{T}, fieldname::Symbol, channel::String, model::M)::String where {M<:ReactiveModel,T<:DataTable}
  string(vue_app_name, raw".\$watch('", fieldname, "', function(newVal, oldVal){

  });\n\n")
end

#===#

function Stipple.stipple_parse(::Type{DataTablePagination}, d::AbstractDict{String,Any})
  dtp = DataTablePagination()

  dtp.sort_by = get!(d, "sortBy", "desc") |> Symbol
  dtp.page = get!(d, "page", 1)
  dtp.descending = get!(d, "descending", false)
  dtp.rows_per_page = get!(d, "rowsPerPage", 10)

  dtp
end

function DataTableOptions(d::AbstractDict)
  DataTableOptions(d["addid"], d["idcolumn"], d["columns"], d["columnspecs"])
end

function DataTableOptions(data::T) where T
  dto = DataTableOptions()
  dto.columns = [Column(string(name), sortable = true, label = string(name)) for name in TablesInterface.columnnames(data)]

  dto
end

"""
    relabel!(dt::DataTable, replacements::Dict{String, String})

Define custom labels for columns in a DataTable.

### Example 1
```
mytable = DataTable(DataFrame(a = [1, missing, missing, 4], b = [2, 3, missing, 4]))
relabel!(mytable, "a" => "My Column A")
```
### Example 2
```
df = DataFrame(a = [1, missing, missing, 4], b = [2, 3, missing, 4])
mytable = DataTable(copy(df)) |> relabel!("a" => "My Column A")
```
"""
function relabel!(dt::DataTable, replacements::Dict{String, String})
    if dt.opts.columns === nothing
        dt.opts.columns = Column[Column(name = n, label = get(replacements, n, n)) for n in names(dt.data)]
    else
        for col in dt.opts.columns
            haskey(replacements, col.name) && (col.label = replacements[col.name])
        end
    end

    dt
end

function relabel!(dt::DataTable, replacements::Pair{String, String}...)
    relabel!(dt, Dict(replacements))
end

function relabel!(replacements::Dict{String, String})
  Base.Fix2(relabel!, replacements)
end

function relabel!(replacements::Pair{String, String}...)
  Base.Fix2(relabel!, Dict(replacements))
end

mutable struct DataTableWithSelection
  var""::R{DataTable}
  _pagination::R{DataTablePagination}
  _selection::R{DataTableSelection}
end

function DataTableWithSelection(data::T) where {T}
  dt = DataTable{T}(data, DataTableOptions())
  DataTableWithSelection(dt,  DataTablePagination(), DataTableSelection())
end

Base.getindex(dt::DataTable, args...) = DataTable(dt.data[args...], dt.opts)
Base.getindex(dt::DataTable, row::Int, col) = DataTable(dt.data[[row], col], dt.opts)
Base.getindex(dt::DataTable, row, col::Int) = DataTable(dt.data[row, col::Int], dt.opts)
Base.getindex(dt::DataTable, row::Int, col::Int) = DataTable(dt.data[[row], [col]], dt.opts)


"""
    rowselection(dt::DataTable, rows, cols = Colon(), idcolumn = dt.opts.addid ? dt.opts.idcolumn : "__id")

Build a table selection based on row numbers.

Standard behavior of Quasar is to include all columns in the selection.

For large tables it might be sufficient to include only the index, when no other use of the selection value is made.
This is achieved by setting `cols` to `nothing`

```
rowselection(dt, 3)
rowselection(dt, 2:5)
rowselection(dt, [2, 4, 7])
rowselection(dt, :, nothing)
```

"""
function rowselection(dt::DataTable, rows, cols = Colon(), idcolumn = dt.opts.addid ? dt.opts.idcolumn : "__id")
  if isnothing(cols)
      [Dict{String, Any}(union([idcolumn, "__id"]) .=> row) for row in (rows == Colon() ? (1:nrow(dt.data)) : rows)]
  else
      dd = Stipple.render(dt[rows, cols])[DATAKEY]
      setindex!.(dd, rows, "__id")
      dt.opts.addid && setindex!.(dd, rows, dt.opts.idcolumn)
      dd |> Vector{Dict{String, Any}}
  end
end

"""
    rowselection(dt::DataTable, idcolumn::Union{String, Symbol}, values, cols = Colon())

Build a table selection based on an index and a value / list of values.
```
rowselection(dt, "a", [1, 3])
rowselection(dt, "a", 2:9)
```
"""
function rowselection(dt::DataTable, idcolumn::Union{String, Symbol}, values, cols = Colon())
    vals = values isa AbstractString ? [values] : [values...]
    rows = findall(x -> x ∈ vals, dt.data[:, idcolumn])
    rowselection(dt, rows, cols)
end

"""
    rowselection(dt::DataTable, idcolumn::Union{String, Symbol}, f::Function, cols = Colon())

Build a table selection based on a function.
```
rowselection(dt, "a", iseven)
rowselection(dt, "a", x -> x > 3)
```
"""
function rowselection(dt::DataTable, idcolumn::Union{String, Symbol}, f::Function, cols = Colon())
    rows = findall(f, dt.data[:, idcolumn])
    rowselection(dt, rows, cols)
end


"""
    rowselection(dt::DataTable, idcolumn::Union{String, Symbol}, regex::Regex, cols = Colon())

Build a table selection based on a Regex.

```julia
rowselection(t, "b", r"hello|World")
```
"""
function rowselection(dt::DataTable, idcolumn::Union{String, Symbol}, regex::Regex, cols = Colon())
    rows = findall(x -> occursin(regex, x), dt.data[:, idcolumn])
    rowselection(dt, rows, cols)
end

"""
    selectrows!(model::ReactiveModel, tablefield::Symbol, selectionfield::Symbol = Symbol(tablefield, "_selection"), args...)
    selectrows!(dt::R{<:DataTable}, dt_selection::R, args...)

Select table rows of a model based on selection criteria. More information on selection syntax can be found in `rowselection`

```julia
@vars TableDemo begin
    @mixin table::TableWithPaginationSelection
end

model = init(TableDemo)
model.table[] = DataTable(DataFrame(a = [1, 2, 4, 6, 8, 10], b = ["Hello", "world", ",", "hello", "sun", "!"]))

selectrows!(model, :table, [1, 2, 6]) # assumes the existence of a field `:table_selection`
selectrows!(model.table, model.table_selection, "b", r"hello|World"i)
selectrows!(model, :table, :table_selection, "a", iseven)
```
"""
function selectrows!(dt::R{<:DataTable}, dt_selection::R, args...)
  dt_selection[] = rowselection(Stipple.Observables.to_value(dt), args...)
end

function selectrows!(model::ReactiveModel, tablefield::Symbol, selectionfield::Symbol, args...)
  getfield(model, selectionfield)[] =
    rowselection(Stipple.Observables.to_value(getfield(model, tablefield)), args...)
end

selectrows!(model::ReactiveModel, tablefield::Symbol, args...) = selectrows!(model, tablefield, Symbol(tablefield, "_selection"), args...)

#=== event handlers ===#

export process_request

function process_request(data, datatable::DataTable, pagination::DataTablePagination, filter::AbstractString = "")
  event = params(:payload, nothing)

  if event !== nothing &&
    isa(get(event, "event", false), AbstractDict) &&
      isa(get(event["event"], "name", false), AbstractString) &&
        event["event"]["name"] == "request"
    event = event["event"]["event"]["pagination"]
  else
    event = Dict()
    event["sortBy"] = pagination.sort_by
    event["descending"] = pagination.descending
    event["page"] = pagination.page
    event["rowsPerPage"] = pagination.rows_per_page
  end

  event["rowsPerPage"] == 0 && (event["rowsPerPage"] = TablesInterface.rowcount(data)) # when Quasar sends 0, that means all rows

  if filter !== pagination._filter || filter !== ""
    pagination._filter = filter
    collector = []
    counter = 0
    for row in eachrow(data)
      counter += 1
      if sum(occursin.(filter, string.(Array(row)))) > 0
        push!(collector, counter)
      end
    end

    if ! isempty(collector)
      fd = data[collector, :]
      pagination.rows_number = length(collector)
    else
      fd = data[!, :]
    end
  else
    fd = data[!, :]
  end

  if event["sortBy"] === nothing
    event["sortBy"] = "desc"
    sort!(fd)
  elseif event["sortBy"] in names(fd)
    sort!(fd, event["sortBy"], rev = event["descending"])
  end

  start_row = (event["page"] - 1) * event["rowsPerPage"] + 1
  end_row = event["page"] * event["rowsPerPage"]

  datatable = typeof(datatable)(fd[(start_row <= pagination.rows_number ? start_row : pagination.rows_number) : (end_row <= pagination.rows_number ? end_row : pagination.rows_number), :], datatable.opts)
  pagination = typeof(pagination)(rows_per_page = event["rowsPerPage"], rows_number = pagination.rows_number, page = event["page"], sort_by = event["sortBy"], descending = event["descending"], _filter = pagination._filter)

  return (data = fd, datatable = datatable, pagination = pagination)
end

register_normal_element("q__td", context = @__MODULE__)
register_normal_element("q__tr", context = @__MODULE__)
register_normal_element("q__th", context = @__MODULE__)

function td(args...; kwargs...)
  q__td(args...; kw(kwargs)...)
end

const qtd = td

mutable struct Td
  args
  kwargs

  Td(args...; kwargs...) = new(args, kwargs)
end

Base.string(td::Td) = td(td.args...; td.kwargs...)


function tr(args...; kwargs...)
  q__tr(args...; kw(kwargs)...)
end

const qtr = tr

mutable struct Tr
  args
  kwargs

  Tr(args...; kwargs...) = new(args, kwargs)
end

Base.string(tr::Tr) = tr(tr.args...; tr.kwargs...)

function th(args...; kwargs...)
  q__th(args...; kw(kwargs)...)
end

const qth = th

mutable struct Th
  args
  kwargs

  Th(args...; kwargs...) = new(args, kwargs)
end

Base.string(th::Th) = th(th.args...; th.kwargs...)

function Base.empty!(dt::DataTable)
    empty!(dt.data)
    return dt
end

end
