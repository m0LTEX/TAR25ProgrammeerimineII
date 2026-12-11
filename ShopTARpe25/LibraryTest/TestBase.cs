using LibraryTest.Macros;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.DependencyInjection;
using ShopTARpe25.ApplicationServices.Services;
using ShopTARpe25.Core.ServiceInterface;
using ShopTARpe25.Data;
using System;

namespace LibraryTest
{
    public abstract class TestBase
    {
        protected IServiceProvider ServiceProvider { get; set; }

        protected TestBase()
        {
            // loob uue teenuse kogu vajalikuks teenuste testimiseks
            var services = new ServiceCollection();

            // lisab vajalikud teenused ja sõltuvused
            SetupServices(services);

            // loob teenusepakkuja
            ServiceProvider = services.BuildServiceProvider();
        }

        protected virtual void SetupServices(IServiceCollection services)
        {
            // registreerib raamatute, lugejate ja laenutuste teenused
            services.AddScoped<IBookServices, BookServices>();
            services.AddScoped<IReaderServices, ReaderServices>();
            services.AddScoped<ILoanServices, LoanServices>();

            // registreerib andmebaasi konteksti
            services.AddDbContext<ShopTARpe25Context>(x =>
            {
                // loob mälusisese andmebaasi
                x.UseInMemoryDatabase(Guid.NewGuid().ToString());

                // eirab tehingutega seotud hoiatust
                x.ConfigureWarnings(b =>
                    b.Ignore(InMemoryEventId.TransactionIgnoredWarning));
            });

            // registreerib makrod
            RegisterMacros(services);
        }

        // vabastab ressursid peale kasutamist
        public void Dispose()
        {
            if (ServiceProvider is IDisposable disposable)
            {
                disposable.Dispose();
            }
        }

        // võimaldab teenust tüübi järgi küsida
        protected T Svc<T>()
        {
            return ServiceProvider.GetService<T>();
        }

        // leiab ja registreerib makrod
        private void RegisterMacros(IServiceCollection services)
        {
            var macroBaseType = typeof(IMacros);

            var macros = macroBaseType.Assembly.GetTypes()
                .Where(t => macroBaseType.IsAssignableFrom(t)
                    && !t.IsInterface && !t.IsAbstract);

            foreach (var macro in macros)
            {
                services.AddSingleton(macro);
            }
        }
    }
}