Class User.Orders Extends (%Persistent, %JSON.Adaptor)
{

Property OrderID As %Integer [ Calculated, SqlComputeCode = {Set {*} = {ID} }, SqlComputed ];

Property Date As %Date [ Required ];

Property Person As User.Persons [ Required ];

Property Meal As User.Meals [ Required ];

Property MealSize As %EnumString(DISPLAYLIST = ",small,big,family", VALUELIST = ",0,1,2") [ Required ];

Property MealPrice As %Float [ Required ];

Property MealDressing As %String(MAXLEN = 20);

Property PaidMethod As %EnumString(DISPLAYLIST = ",cash,paypal", VALUELIST = ",0,1");

Index Order On (Date, Person, Meal, MealSize) [ Unique ];

Storage Default
{
<Data name="OrdersDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Date</Value>
</Value>
<Value name="3">
<Value>Person</Value>
</Value>
<Value name="4">
<Value>MealSize</Value>
</Value>
<Value name="5">
<Value>Meal</Value>
</Value>
<Value name="6">
<Value>MealPrice</Value>
</Value>
<Value name="7">
<Value>Dressing</Value>
</Value>
<Value name="8">
<Value>MealDressing</Value>
</Value>
<Value name="9">
<Value>Paid</Value>
</Value>
<Value name="10">
<Value>PaidMethod</Value>
</Value>
</Data>
<DataLocation>^User.OrdersD</DataLocation>
<DefaultData>OrdersDefaultData</DefaultData>
<IdLocation>^User.OrdersD</IdLocation>
<IndexLocation>^User.OrdersI</IndexLocation>
<StreamLocation>^User.OrdersS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
