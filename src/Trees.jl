module Trees

using Stipple, StippleUI, StippleUI.API
import ..Genie.Renderer.Html: HTMLString, normal_element, register_normal_element

export tree, TreeSelectable

register_normal_element("q__tree", context = @__MODULE__)

"""
    tree(args...; kwargs...)

The `tree` component displays hierarchical data. Each node is a `Dict` with a `label` and optional
`children`, `icon`, `avatar`, `img`, `disabled`, `selectable`, `tickable`, ... fields.
`nodekey` names the field that uniquely identifies a node and is required.

Bind `selected`, `expanded` and `ticked` with `v-model:` to keep them in sync with the model.
The `TreeSelectable` mixin provides all four fields at once: `@mixin mytree::TreeSelectable(nodes)` defines
`mytree`, `mytree_selected`, `mytree_expanded` and `mytree_ticked`, to be used as
`tree(nodes = :mytree, nodekey = "label", var"v-model:selected" = :mytree_selected)`.

----------
### Example
----------

### Model

```julia
@app begin
    @out nodes = [
        Dict(:label => "Satisfied customers", :icon => "person", :children => [
            Dict(:label => "Good food", :icon => "restaurant_menu", :children => [
                Dict(:label => "Quality ingredients"), Dict(:label => "Good recipe")]),
            Dict(:label => "Good service", :icon => "room_service", :children => [
                Dict(:label => "Prompt attention"), Dict(:label => "Professional waiter")])
        ])
    ]
    @in selected = ""
    @in expanded = ["Satisfied customers"]
    @in ticked = String[]

    @onchange selected begin
        @info "selected: \$selected"
    end
end
```

### View

```julia
tree(nodes = :nodes, nodekey = "label", tickstrategy = "leaf",
    var"v-model:selected" = :selected, var"v-model:expanded" = :expanded, var"v-model:ticked" = :ticked)
```

----------
### Arguments
----------

1. Content
    * `nodes::Vector` - The array of nodes that designates the tree structure
    * `nodekey::String` - The property name of each node object that holds a unique node id
    * `labelkey::String` - The property name of each node object that holds the label of the node; default `"label"`
    * `childrenkey::String` - The property name of each node object that holds the list of children of the node; default `"children"`
    * `noconnectors::Bool` - Do not display the connector lines between nodes
    * `nonodeslabel::String` - Override default "No nodes" label
    * `noresultslabel::String` - Override default "No results" label when filtering
2. State
    * `selected` - Key of the selected node; use `var"v-model:selected"` to sync it with the model
    * `expanded::Vector` - Keys of the expanded nodes; use `var"v-model:expanded"` to sync it with the model
    * `ticked::Vector` - Keys of the ticked nodes; use `var"v-model:ticked"` to sync it with the model
    * `defaultexpandall::Bool` - Expand all nodes on first render
    * `noselectionunset::Bool` - Do not allow the user to unselect a node by clicking it again
3. Behavior
    * `tickstrategy::String` - The type of strategy to use for the selection of the nodes ex. `"none"`, `"strict"`, `"leaf"`, `"leaf-filtered"`
    * `filter::String` - The text value to be used for filtering nodes
    * `accordion::Bool` - Allow only one sibling node to be expanded at a time
4. Style
    * `color::String` - Color name for the component from the Quasar Color Palette
    * `controlcolor::String` - Color name for the checkboxes
    * `textcolor::String` - Color name for the text
    * `selectedcolor::String` - Color name for the selected node
    * `dense::Bool` - Dense mode; occupies less space
    * `dark::Bool` - Notify the component that the background is a dark color
"""
function tree(args...; kwargs...)
  q__tree(args...; kw(kwargs)...)
end

Base.Base.@kwdef struct TreeSelectable
  var""::R{Vector{Dict{Symbol, Any}}} = Dict{Symbol, Any}[]
  _selected::R{String} = ""
  _expanded::R{Vector{String}} = String[]
  _ticked::R{Vector{String}} = String[]
end

TreeSelectable(tree; kwargs...) = TreeSelectable(; var"" = tree, kwargs...)

end