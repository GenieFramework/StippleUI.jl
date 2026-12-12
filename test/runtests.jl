using Test

using StippleUI
using Stipple

@testset "Extensions" begin
    @test_throws MethodError DataTable()
    using DataFrames
    @test DataTable().data == DataFrame()

    df = DataFrame(:a => [1, 2, 3], :b => ["a", "b", "c"])
    dt = DataTable(df)
    dict = render(DataTable(df))
    dt_target = DataTable(deepcopy(df))
    empty!(dt_target.data)
    @test Stipple.convertvalue(R(dt_target), dict).data == dt.data
end

@testset "Parsers" begin
    doc_string = """<div>
        <q-input v-model="message"/>
                <br>
        <p> Message: {{message}}</p>
        <p> Vowel count: {{vowels}} vowels.</p>
    </div>"""
    
    result = """htmldiv([
        textfield("", :message, ),
        br(),
        p(
            "Message: {{message}}"
        ),
        p(
            "Vowel count: {{vowels}} vowels."
        )
    ])"""
    
    @test parse_vue_html(doc_string) == result
    
    result = """htmldiv([
        textfield("", :message, )
    
        br()
    
        p(
            "Message: {{message}}"
        )
    
        p(
            "Vowel count: {{vowels}} vowels."
        )
    ])"""
    
    @test parse_vue_html(doc_string, vec_sep = "\n\n") == result
    
    @test prettify("<template #[`body-cell-\${col}`]=props>test</template>") == "<template #[`body-cell-\${col}`]=\"props\">\n    test\n</template>"
    end

@testset "Tree attributes" begin
    html = tree(nodes = :nodes, nodekey = "id", labelkey = "name", childrenkey = "kids", tickstrategy = "leaf", defaultexpandall = true)
    for attr in ["node-key=\"id\"", "label-key=\"name\"", "children-key=\"kids\"", "tick-strategy=\"leaf\"", "default-expand-all"]
        @test occursin(attr, html)
    end
end
