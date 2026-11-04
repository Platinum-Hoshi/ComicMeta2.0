Add-Type -AssemblyName PresentationFramework

[xml]$xaml = @"
<Window xmlns="http://shemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://shemas.microsoft.com/winfx/2006/xaml"
        Title="ComicMeta" Width="1100" Height="760"
        WindowStartupLocation="CenterScreen">
    <TextBlock Text="Hallo ComicMeta" Margin="20" FontSize="20"/>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Window.Markup.XamlReader]::Load($reader)

$null = $window.ShowDialog()
