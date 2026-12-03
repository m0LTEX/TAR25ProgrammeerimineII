--teeme andmebaasi
if db_id('IndexLabDB') is null
create database IndexLabDB
go

--andmebaasi valimine
use IndexLabDB
go

--loome schema
if schema_id('IndexLab') is null
exec('create schema IndexLab')

--kustutame vanad tabelid
if object_id('IndexLab.TicketEvent', 'U') is not null
drop table IndexLab.TicketEvent

if object_id('IndexLab.Ticket', 'U') is not null
drop table IndexLab.Ticket

--teeme tabeli Ticket
create table IndexLab.Ticket
(
    TicketId bigint identity(1,1) not null primary key,
    TenantId int not null,
    Status varchar(12) not null,
    Priority tinyint not null,
    CreatedAt datetime2(3) not null,
    AssigneeId bigint null,
    Subject nvarchar(200) not null
)

--teeme tabeli TicketEvent
create table IndexLab.TicketEvent
(
    EventId bigint identity(1,1) not null primary key,
    TicketId bigint not null,
    EventAt datetime2(3) not null,
    Kind varchar(16) not null,
    Body nvarchar(max) null,
    foreign key (TicketId) references IndexLab.Ticket(TicketId)
)

--sisestame Ticket tabelisse 40000 rida
;with N as
(
    select top (40000)
    row_number() over(order by (select null)) as n
    from sys.all_objects a
    cross join sys.all_objects b
)

insert into IndexLab.Ticket
(TenantId, Status, Priority, CreatedAt, AssigneeId, Subject)

select
case when n%4=0 then 1 else 2+(n%49) end,
case when n%10<4 then 'Open'
     when n%10<8 then 'Closed'
     else 'Pending' end,
convert(tinyint,n%5),
dateadd(second,-convert(int,n%31536000),
convert(datetime2(3),'2025-01-01')),
case when n%7=0 then null else n%900+1 end,
concat('Pilet ',n)
from N

--sisestame TicketEvent tabelisse andmed
insert into IndexLab.TicketEvent
(TicketId, EventAt, Kind, Body)

select
t.TicketId,
dateadd(minute,(v.n/2)*7,t.CreatedAt),
case v.n%4
    when 0 then 'Comment'
    when 1 then 'Status'
    when 2 then 'Assign'
    else 'System'
end,
replicate(convert(nvarchar(max),'x'),100)

from IndexLab.Ticket t
cross join
(values(1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) v(n)
where v.n <= 1+(t.TicketId%12)

--loome indeksid
create index IX_Ticket_Tenant_Created
on IndexLab.Ticket(TenantId, CreatedAt)
include(Status, Priority)

create index IX_Ticket_Tenant_Status_Created
on IndexLab.Ticket(TenantId, Status, CreatedAt)
include(Priority)

--vaatame tabelite sisu
select * from IndexLab.Ticket
select * from IndexLab.TicketEvent


--1.1
--kuvame 40 avatud piletit

declare @TenantId int
declare @LastPriority tinyint
declare @LastCreatedAt datetime2(3)
declare @LastTicketId bigint

--valime rentniku
set @TenantId = 1

--eelmise lehe viimase pileti andmed
set @LastPriority = 2
set @LastCreatedAt = '2024-12-31 23:46:48.000'
set @LastTicketId = 792

select top (40) *
from IndexLab.Ticket
where TenantId = @TenantId
and Status = 'Open'
and
(
    @LastTicketId is null
    or Priority < @LastPriority
    or (Priority = @LastPriority and CreatedAt < @LastCreatedAt)
    or (Priority = @LastPriority and CreatedAt = @LastCreatedAt
        and TicketId < @LastTicketId)
)
order by Priority desc, CreatedAt desc, TicketId desc



--1.2
--loome kaks erinevat indeksit

--esimene indeks ainult Open staatusele
create index IX_Ticket_Open
on IndexLab.Ticket(TenantId, Priority desc, CreatedAt desc, TicketId desc)
include(AssigneeId)
where Status = 'Open'

--teine indeks erinevatele staatustele
create index IX_Ticket_Status
on IndexLab.Ticket(TenantId, Status, Priority desc, CreatedAt desc, TicketId desc)
include(AssigneeId)



--1.3
--loome salvestatud protseduuri

go

create procedure IndexLab_Piletid
    @TenantId int,
    @Status varchar(12)
as
begin

    --kui staatus on Open
    if @Status = 'Open'
    begin
        select top (40) *
        from IndexLab.Ticket
        where TenantId = @TenantId
        and Status = 'Open'
        order by Priority desc, CreatedAt desc, TicketId desc
        option (recompile)
    end

    --teiste staatuste jaoks
    else
    begin
        select top (40) *
        from IndexLab.Ticket
        where TenantId = @TenantId
        and Status = @Status
        order by Priority desc, CreatedAt desc, TicketId desc
        option (recompile)
    end

end
go

exec IndexLab_Piletid 1, 'Open'



--1.4
--kontrollime piletite arvu

select count(*) as PiletiteArv
from IndexLab.Ticket
where TenantId = 1
and Status = 'Open'


--kontrollime avatud piletite arvu
select count(*) as OpenPiletid
from IndexLab.Ticket
where Status = 'Open'


--leiame 10. ja 200. lehe eelmise pileti andmed
declare @P10Priority tinyint
declare @P10CreatedAt datetime2(3)
declare @P10TicketId bigint

declare @P200Priority tinyint
declare @P200CreatedAt datetime2(3)
declare @P200TicketId bigint


--10. lehe eelmine viimane pilet
select
@P10Priority = Priority,
@P10CreatedAt = CreatedAt,
@P10TicketId = TicketId
from IndexLab.Ticket
where Status = 'Open'
order by Priority desc, CreatedAt desc, TicketId desc
offset 359 rows fetch next 1 rows only


--200. lehe eelmine viimane pilet
select
@P200Priority = Priority,
@P200CreatedAt = CreatedAt,
@P200TicketId = TicketId
from IndexLab.Ticket
where Status = 'Open'
order by Priority desc, CreatedAt desc, TicketId desc
offset 7999 rows fetch next 1 rows only


--mootmise alustamine
set statistics io on
set statistics time on


--OFFSET/FETCH

--1. leht
select *
from IndexLab.Ticket
where Status = 'Open'
order by Priority desc, CreatedAt desc, TicketId desc
offset 0 rows fetch next 40 rows only


--10. leht
select *
from IndexLab.Ticket
where Status = 'Open'
order by Priority desc, CreatedAt desc, TicketId desc
offset 360 rows fetch next 40 rows only


--200. leht
select *
from IndexLab.Ticket
where Status = 'Open'
order by Priority desc, CreatedAt desc, TicketId desc
offset 7960 rows fetch next 40 rows only


--Votmekursoriga lehekyljed

--1. leht
select top (40) *
from IndexLab.Ticket
where Status = 'Open'
order by Priority desc, CreatedAt desc, TicketId desc


--10. leht
select top (40) *
from IndexLab.Ticket
where Status = 'Open'
and
(
    Priority < @P10Priority
    or (Priority = @P10Priority and CreatedAt < @P10CreatedAt)
    or (Priority = @P10Priority and CreatedAt = @P10CreatedAt
        and TicketId < @P10TicketId)
)
order by Priority desc, CreatedAt desc, TicketId desc


--200. leht
select top (40) *
from IndexLab.Ticket
where Status = 'Open'
and
(
    Priority < @P200Priority
    or (Priority = @P200Priority and CreatedAt < @P200CreatedAt)
    or (Priority = @P200Priority and CreatedAt = @P200CreatedAt
        and TicketId < @P200TicketId)
)
order by Priority desc, CreatedAt desc, TicketId desc


--mootmise lopetamine
set statistics io off
set statistics time off




-- 1.4.1 mõõtmised
--keyset pagination 200. leht

--leiame 200. lehe eelmise pileti andmed
declare @P200Priority tinyint
declare @P200CreatedAt datetime2(3)
declare @P200TicketId bigint

select
@P200Priority = Priority,
@P200CreatedAt = CreatedAt,
@P200TicketId = TicketId
from IndexLab.Ticket
where Status = 'Open'
order by Priority desc, CreatedAt desc, TicketId desc
offset 7999 rows fetch next 1 rows only

set statistics io on
set statistics time on

--5 proovikäivitust
declare @i int = 1

while @i <= 5
begin
    select top (40) *
    from IndexLab.Ticket
    where Status = 'Open'
    and
    (
        Priority < @P200Priority
        or (Priority = @P200Priority and CreatedAt < @P200CreatedAt)
        or (Priority = @P200Priority and CreatedAt = @P200CreatedAt
            and TicketId < @P200TicketId)
    )
    order by Priority desc, CreatedAt desc, TicketId desc

    set @i = @i + 1
end

--10 mõõtmist
set @i = 1

while @i <= 10
begin
    select top (40) *
    from IndexLab.Ticket
    where Status = 'Open'
    and
    (
        Priority < @P200Priority
        or (Priority = @P200Priority and CreatedAt < @P200CreatedAt)
        or (Priority = @P200Priority and CreatedAt = @P200CreatedAt
            and TicketId < @P200TicketId)
    )
    order by Priority desc, CreatedAt desc, TicketId desc

    set @i = @i + 1
end

set statistics io off
set statistics time off



--2.1
--leiame iga pileti viimase sündmuse
declare @TenantId int
set @TenantId = 1

select
    t.TicketId,
    e.EventAt,
    e.Kind
from
(
    select top (40) TicketId, Priority, CreatedAt
    from IndexLab.Ticket
    where TenantId = @TenantId
    and Status = 'Open'
    order by Priority desc, CreatedAt desc, TicketId desc
) t
outer apply
(
    select top (1)
        EventAt,
        Kind
    from IndexLab.TicketEvent
    where TicketId = t.TicketId
    order by EventAt desc, EventId desc
) e
order by t.Priority desc, t.CreatedAt desc, t.TicketId desc


--alternatiivne lahendus row_number abil
;with ViimasedSundmused as
(
    select
        TicketId,
        EventAt,
        Kind,
        row_number() over
        (
            partition by TicketId
            order by EventAt desc, EventId desc
        ) as rn
    from IndexLab.TicketEvent
)
select
    t.TicketId,
    v.EventAt,
    v.Kind
from
(
    select top (40) TicketId, Priority, CreatedAt
    from IndexLab.Ticket
    where TenantId = 1
    and Status = 'Open'
    order by Priority desc, CreatedAt desc, TicketId desc
) t
left join ViimasedSundmused v
    on t.TicketId = v.TicketId
    and v.rn = 1
order by t.Priority desc, t.CreatedAt desc, t.TicketId desc



--2.2
--loome indeksi viimase sündmuse leidmiseks
create nonclustered index IX_TicketEvent_Ticket_Last
on IndexLab.TicketEvent
(
    TicketId,
    EventAt desc,
    EventId desc
)
include (Kind)



--2.3
--leiame sama ajaga sündmused
select
    TicketId,
    EventAt,
    count(*) as KordusteArv,
    min(EventId) as MinEventId,
    max(EventId) as MaxEventId
from IndexLab.TicketEvent
group by TicketId, EventAt
having count(*) > 1
order by TicketId, EventAt

--kontrollime viimase sündmuse EventId väärtust
select
    t.TicketId,
    e.EventAt,
    e.EventId,
    e.Kind
from
(
    select top (10) TicketId
    from IndexLab.TicketEvent
    group by TicketId, EventAt
    having count(*) > 1
    order by TicketId
) t
cross apply
(
    select top (1)
        EventAt,
        EventId,
        Kind
    from IndexLab.TicketEvent
    where TicketId = t.TicketId
    order by EventAt desc, EventId desc
) e
order by t.TicketId

--leiame kõige rohkem sündmusi omava pileti
select top (10)
    TicketId,
    count(*) as SundmusteArv
from IndexLab.TicketEvent
group by TicketId
order by count(*) desc

--leiame 10 piletit, kus on kõige rohkem sündmusi
select top (10)
    TicketId,
    count(*) as SundmusteArv
from IndexLab.TicketEvent
group by TicketId
order by count(*) desc


--2.4. Kuupäevavahemiku kasutamine
declare @TenantId int = 1
declare @Day date = '2024-12-31'

select *
from IndexLab.Ticket
where TenantId = @TenantId
and CreatedAt >= convert(datetime2(3), @Day)
and CreatedAt < dateadd(day, 1, convert(datetime2(3), @Day))


--kontrollime päeva viimast millisekundit
declare @LastMillisecond datetime2(3) = '2024-12-31 23:59:59.999'

select
    @LastMillisecond as ViimaneMillisekund,
    case
        when @LastMillisecond >= convert(datetime2(3), @Day)
        and @LastMillisecond < dateadd(day, 1, convert(datetime2(3), @Day))
        then 'Kuulub vahemikku'
        else 'Ei kuulu vahemikku'
    end as Kontroll

--2.5. Indeksite kasutamise võrdlus
--esimene päring ilma Status tingimuseta

declare @TenantId25 int = 1
declare @Day25 date = '2024-12-31'

select
    TenantId,
    CreatedAt,
    Status,
    Priority
from IndexLab.Ticket
where TenantId = @TenantId25
and CreatedAt >= convert(datetime2(3), @Day25)
and CreatedAt < dateadd(day, 1, convert(datetime2(3), @Day25))


--teine päring koos Status tingimusega

declare @TenantId25b int = 1
declare @Day25b date = '2024-12-31'

select
    TenantId,
    CreatedAt,
    Status,
    Priority
from IndexLab.Ticket
where TenantId = @TenantId25b
and Status = 'Open'
and CreatedAt >= convert(datetime2(3), @Day25b)
and CreatedAt < dateadd(day, 1, convert(datetime2(3), @Day25b))


--2.6
--kontrollime indeksi kasutamist

select
    i.name as IndeksiNimi,
    s.user_seeks,
    s.user_scans,
    s.user_lookups,
    s.user_updates,
    s.last_user_seek,
    s.last_user_scan,
    s.last_user_lookup
from sys.indexes i
left join sys.dm_db_index_usage_stats s
    on i.object_id = s.object_id
    and i.index_id = s.index_id
    and s.database_id = db_id()
where i.object_id = object_id('IndexLab.Ticket')
and i.name = 'IX_Ticket_Tenant_Status_Created'


--3.1
--valime kaks indeksit kogu koormuse jaoks

--A indeks avatud piletite jaoks
create index IX_Ticket_Open
on IndexLab.Ticket
(
    TenantId,
    Priority desc,
    CreatedAt desc,
    TicketId desc
)
include (AssigneeId)
where Status = 'Open'


--B indeks viimase sündmuse leidmiseks
create nonclustered index IX_TicketEvent_Ticket_Last
on IndexLab.TicketEvent
(
    TicketId,
    EventAt desc,
    EventId desc
)
include (Kind)


--3.2
--mõõdame indeksi suurust enne Subject lisamist

select
    i.name as IndeksiNimi,
    sum(ps.page_count) as LehtedeArv,
    sum(ps.page_count) * 8 as SuurusKB
from sys.indexes i
join sys.dm_db_index_physical_stats
(
    db_id(),
    object_id('IndexLab.Ticket'),
    null,
    null,
    'DETAILED'
) ps
    on i.object_id = ps.object_id
    and i.index_id = ps.index_id
where i.name = 'IX_Ticket_Open'
group by i.name

-- testime päringut Subject veeruga
select top (40)
    TicketId,
    TenantId,
    Status,
    Priority,
    CreatedAt,
    AssigneeId,
    Subject
from IndexLab.Ticket
where TenantId = 1
and Status = 'Open'
order by Priority desc, CreatedAt desc, TicketId desc

-- testime indeksit koos Subject veeruga

create nonclustered index IX_Ticket_Open_Subject_Test
on IndexLab.Ticket
(
    TenantId,
    Priority desc,
    CreatedAt desc,
    TicketId desc
)
include (AssigneeId, Subject)
where Status = 'Open'

-- võrdleme indeksite suurust

select
    i.name as IndeksiNimi,
    sum(ps.used_page_count) as LehtedeArv,
    sum(ps.used_page_count) * 8 as SuurusKB
from sys.indexes i
join sys.dm_db_partition_stats ps
    on i.object_id = ps.object_id
    and i.index_id = ps.index_id
where i.name in ('IX_Ticket_Open', 'IX_Ticket_Open_Subject_Test')
group by i.name
order by i.name
------
set statistics io on
set statistics time on

select top (40)
    TicketId,
    TenantId,
    Status,
    Priority,
    CreatedAt,
    AssigneeId,
    Subject
from IndexLab.Ticket with (index(IX_Ticket_Open_Subject_Test))
where TenantId = 1
and Status = 'Open'
order by Priority desc, CreatedAt desc, TicketId desc
-----
drop index IX_Ticket_Open_Subject_Test
on IndexLab.Ticket
go

create nonclustered index IX_Ticket_Open_Subject_Test
on IndexLab.Ticket
(
    TenantId,
    Priority desc,
    CreatedAt desc,
    TicketId desc
)
include (AssigneeId, Subject, Status)
where Status = 'Open'
-----
set statistics io on
set statistics time on

select top (40)
    TicketId,
    TenantId,
    Status,
    Priority,
    CreatedAt,
    AssigneeId,
    Subject
from IndexLab.Ticket with (index(IX_Ticket_Open_Subject_Test))
where TenantId = 1
and Status = 'Open'
order by Priority desc, CreatedAt desc, TicketId desc
----
select
    i.name as IndeksiNimi,
    sum(ps.used_page_count) as LehtedeArv,
    sum(ps.used_page_count) * 8 as SuurusKB
from sys.indexes i
join sys.dm_db_partition_stats ps
    on i.object_id = ps.object_id
    and i.index_id = ps.index_id
where i.name in ('IX_Ticket_Open', 'IX_Ticket_Open_Subject_Test')
group by i.name
order by i.name

-- 3.3
-- lülitame sisse päringute mõõtmise

set statistics io on
set statistics time on

-- kontrollime samu parameetreid
declare @TenantId int = 1

select top (40)
    TicketId,
    TenantId,
    Status,
    Priority,
    CreatedAt,
    AssigneeId,
    Subject
from IndexLab.Ticket
where TenantId = @TenantId
and Status = 'Open'
order by Priority desc, CreatedAt desc, TicketId desc

-- 3.3
-- variant A: vana indeks

set statistics io on
set statistics time on

declare @i int = 1

-- 5 soojenduskäivitust
while @i <= 5
begin
    select top (40)
        TicketId, TenantId, Status,
        Priority, CreatedAt, AssigneeId, Subject
    from IndexLab.Ticket with (index(IX_Ticket_Open))
    where TenantId = 1
    and Status = 'Open'
    order by Priority desc, CreatedAt desc, TicketId desc

    set @i = @i + 1
end

-- 10 mõõdetud käivitust
set @i = 1

while @i <= 10
begin
    select top (40)
        TicketId, TenantId, Status,
        Priority, CreatedAt, AssigneeId, Subject
    from IndexLab.Ticket with (index(IX_Ticket_Open))
    where TenantId = 1
    and Status = 'Open'
    order by Priority desc, CreatedAt desc, TicketId desc

    set @i = @i + 1
end

-- 3.3
-- variant B: uus indeks Subject veeruga

set statistics io on
set statistics time on

declare @i int = 1

-- 5 soojenduskäivitust
while @i <= 5
begin
    select top (40)
        TicketId, TenantId, Status,
        Priority, CreatedAt, AssigneeId, Subject
    from IndexLab.Ticket with (index(IX_Ticket_Open_Subject_Test))
    where TenantId = 1
    and Status = 'Open'
    order by Priority desc, CreatedAt desc, TicketId desc

    set @i = @i + 1
end

-- 10 mõõdetud käivitust
set @i = 1

while @i <= 10
begin
    select top (40)
        TicketId, TenantId, Status,
        Priority, CreatedAt, AssigneeId, Subject
    from IndexLab.Ticket with (index(IX_Ticket_Open_Subject_Test))
    where TenantId = 1
    and Status = 'Open'
    order by Priority desc, CreatedAt desc, TicketId desc

    set @i = @i + 1
end