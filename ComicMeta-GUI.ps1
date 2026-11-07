Add-Type -AssemblyName PresentationFramework

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="ComicMeta" Width="1100" Height="760"
        WindowStartupLocation="CenterScreen">
        <Window.Resources>
            <Style TargetType="TextBlock">
                <Setter Property="VerticalAlignment" Value="Center"/>
                <Setter Property="Margin" Value="0,0,8,0"/>
            </Style>
            <Style TargetType="TextBox">
                <Setter Property="Margin" Value="0,4,16,4"/>
                <Setter Property="Padding" Value="4,3"/>
            </Style>
        </Window.Resources>

        <Grid Margin="12">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>  <!-- 0: Allgemein -->
                <RowDefinition Height="*"/>     <!-- 1: Dateiliste (kommt später) -->
                <RowDefinition Height="140"/>   <!-- 2: Log + Ausführen (kommt später) -->
            </Grid.RowDefinitions>

            <GroupBox Grid.Row="0" Header="Allgemein (gilt für alle Comics)" Padding="8">
                <Grid>
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="Auto"/> <!-- Beschriftung links -->
                        <ColumnDefinition Width="*"/>    <!-- Feld links -->
                        <ColumnDefinition Width="Auto"/> <!-- Beschriftung rechts -->
                        <ColumnDefinition Width="*"/>    <!-- Feld rechts -->
                    </Grid.ColumnDefinitions>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>

                    <TextBlock Grid.Row="0" Grid.Column="0" Text="Universum *"/>
                    <TextBox   Grid.Row="0" Grid.Column="1" x:Name="TxtUniverse"/>
                    <TextBlock Grid.Row="0" Grid.Column="2" Text="Serie *"/>
                    <TextBox   Grid.Row="0" Grid.Column="3" x:Name="TxtSerie"/>

                    <TextBlock Grid.Row="1" Grid.Column="0" Text="Arc (optional)"/>
                    <TextBox   Grid.Row="1" Grid.Column="1" x:Name="TxtArc"/>
                    <TextBlock Grid.Row="1" Grid.Column="2" Text="Publisher *"/>
                    <TextBox   Grid.Row="1" Grid.Column="3" x:Name="TxtPublisher"/>

                    <TextBlock Grid.Row="2" Grid.Column="0" Text="Genre *"/>
                    <TextBox   Grid.Row="2" Grid.Column="1" x:Name="TxtGenre"/>
                    <TextBlock Grid.Row="2" Grid.Column="2" Text="Sprache (ISO)"/>
                    <TextBox   Grid.Row="2" Grid.Column="3" x:Name="TxtLanguage" Text="en"/>

                    <TextBlock Grid.Row="3" Grid.Column="0" Text="Start-Nr. Serie"/>
                    <TextBox   Grid.Row="3" Grid.Column="1" x:Name="TxtStartNumber" Text="1"
                               Width="80" HorizontalAlignment="Left"/>
                    <TextBlock Grid.Row="3" Grid.Column="2" Text="Start-Nr. Arc"/>
                    <TextBox   Grid.Row="3" Grid.Column="3" x:Name="TxtStartArcNumber" Text="1"
                               Width="80" HorizontalAlignment="Left"/>
                </Grid>
            </GroupBox>
        </Grid>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [System.Windows.Markup.XamlReader]::Load($reader)

$null = $window.ShowDialog()
