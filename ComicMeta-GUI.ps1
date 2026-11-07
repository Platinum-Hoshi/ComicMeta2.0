Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName System.Windows.Forms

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
            <Style TargetType="Button">
                <Setter Property="Margin" Value="0,0,6,0"/>
                <Setter Property="Padding" Value="10,4"/>
                <Setter Property="MinWidth" Value="34"/>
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
                    <TextBlock Grid.Row="4" Grid.Column="0" Text="Zielordner (optional)"/>
                    <DockPanel Grid.Row="4" Grid.Column="1" Grid.ColumnSpan="3">
                        <Button DockPanel.Dock="Right" x:Name="BtnBrowseTarget" Content="..."
                                Margin="0,4,16,4" ToolTip="Zielordner wählen"/>
                        <TextBox x:Name="TxtTarget" Margin="0,4,6,4"
                                ToolTip="Leer = Dateien werden im selben Ordner umbenannt"/>
                    </DockPanel>
                </Grid>
            </GroupBox>
            <GroupBox Grid.Row="1" Header="Dateien" Padding="8" Margin="0,10,0,10">
                <DockPanel>
                    <!-- Knöpfe unter der Liste -->
                    <StackPanel DockPanel.Dock="Bottom" Orientation="Horizontal" Margin="0,8,0,0">
                        <Button x:Name="BtnAdd"     Content="+" FontWeight="Bold" ToolTip="Datei hinzufügen"/>
                        <Button x:Name="BtnAddMany" Content="Mehrere hinzufügen..."/>
                        <Button x:Name="BtnUp"      Content="&#x2191;" ToolTip="Nach oben"/>
                        <Button x:Name="BtnDown"    Content="&#x2193;" ToolTip="Nach unten"/>
                        <Button x:Name="BtnRemove"  Content="Entfernen"/>
                    </StackPanel>

                    <!-- Die Liste selbst -->
                    <DataGrid x:Name="FileGrid" AutoGenerateColumns="False" CanUserAddRows="False"
                              CanUserSortColumns="False" SelectionMode="Single"
                              HeadersVisibility="Column" GridLinesVisibility="Horizontal" RowHeight="26">
                        <DataGrid.Columns>
                            <DataGridTextColumn Header="Nr."     Binding="{Binding Number}"    IsReadOnly="True" Width="50"/>
                            <DataGridTextColumn Header="Arc-Nr." Binding="{Binding ArcNumber}" IsReadOnly="True" Width="60"/>
                            <DataGridTextColumn Header="Datei"   Binding="{Binding FileName}"  IsReadOnly="True" Width="2*"/>
                            <DataGridTextColumn Header="Datum (dd.MM.yyyy)" Binding="{Binding Date}" Width="140"/>
                            <DataGridTextColumn Header="Neuer Name" Binding="{Binding NewName}" IsReadOnly="True" Width="3*"/>
                        </DataGrid.Columns>
                    </DataGrid>
                </DockPanel>
            </GroupBox>
            <Grid Grid.Row="2">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <TextBox Grid.Column="0" x:Name="TxtLog" IsReadOnly="True" TextWrapping="Wrap"
                         VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="12"
                         Margin="0,0,10,0"/>
                <Button Grid.Column="1" x:Name="BtnRun" Content="Ausführen" IsEnabled="False"
                        VerticalAlignment="Bottom" Padding="20,8" FontWeight="Bold"/>
            </Grid>
        </Grid>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [System.Windows.Markup.XamlReader]::Load($reader)

# --- Alle Controls mit x:Name einsammeln ---
$ui = @{}
$xaml.SelectNodes("//*[@*[local-name()='Name']]") | ForEach-Object {
    $name = $_.GetAttribute("Name", "http://schemas.microsoft.com/winfx/2006/xaml")
    $ui[$name] = $window.FindName($name)
}

# --- Hilfsfunktion: Meldung ins Log schreiben ---
function Write-Log([string]$msg) {
    $ui.TxtLog.AppendText("[{0:HH:mm:ss}] {1}`r`n" -f (Get-Date), $msg)
    $ui.TxtLog.ScrollToEnd()
}

# --- Knopf "..." : Zielordner wählen ---
$ui.BtnBrowseTarget.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = "Zielordner wählen"

    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $ui.TxtTarget.Text = $dlg.SelectedPath
        Write-Log "Zielordner: $($dlg.SelectedPath)"
    }
})

Write-Log "ComicMeta bereit."

$null = $window.ShowDialog()
