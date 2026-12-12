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

@testset "RangeData" begin
    parse_rd(T, min, max) = Stipple.stipple_parse(T, Dict{String,Any}("min" => min, "max" => max))

    @test render(RangeData(0.2, 0.8)) == Dict(:min => 0.2, :max => 0.8)
    @test render(RangeData(0.0:0.1:0.5)) == Dict(:min => 0.0, :max => 0.5)
    @test render(RangeData{Float64}(35.4, 36.3)) == Dict(:min => 35.4, :max => 36.3)
    @test render(RangeData{Float64}(0:0.1:0.5)) == Dict(:min => 0.0, :max => 0.5)
    @test render(parse_rd(RangeData{Float64}, 0.1, 0.5)) == Dict(:min => 0.1, :max => 0.5)
    @test render(parse_rd(RangeData, 0.3, 0.9)) == Dict(:min => 0.3, :max => 0.9)

    @test RangeData(18:80).range === 18:80
    @test RangeData(1:2:10).range === 1:9
    @test RangeData{Float64}(18:80).range === UnitRange(18.0, 80.0)
    @test RangeData(0.0, 1.0).range === UnitRange(0.0, 1.0)
    @test parse_rd(RangeData{Int}, 20, 50).range === 20:50
end
