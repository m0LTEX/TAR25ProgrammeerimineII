using Microsoft.EntityFrameworkCore;
using ShopTARpe25.Core.Domain;
using ShopTARpe25.Core.ServiceInterface;
using ShopTARpe25.Data;

namespace ShopTARpe25.ApplicationServices.Services
{
    public class LibraryServices : ILibraryServices
    {
        private readonly ShopTARpe25Context _context;

        public LibraryServices(ShopTARpe25Context context)
        {
            _context = context;
        }

        // Lisab uue kirje raamatukogusse
        public async Task<Library> Create(Library library)
        {
            library.Id = Guid.NewGuid();

            await _context.Librarys.AddAsync(library);
            await _context.SaveChangesAsync();

            return library;
        }

        // Muudab olemasoleva kirje andmeid
        public async Task<Library?> Update(Library library)
        {
            var domain = await _context.Librarys
                .FirstOrDefaultAsync(x => x.Id == library.Id);

            if (domain == null)
            {
                return null;
            }

            domain.BookId = library.BookId;
            domain.ReaderId = library.ReaderId;
            domain.LoanDate = library.LoanDate;
            domain.ReturnDate = library.ReturnDate;

            await _context.SaveChangesAsync();

            return domain;
        }

        // Otsib kirjet ID järgi
        public async Task<Library?> DetailAsync(Guid id)
        {
            return await _context.Librarys
                .FirstOrDefaultAsync(x => x.Id == id);
        }

        // Kustutab kirje
        public async Task<Library?> Delete(Guid id)
        {
            var result = await _context.Librarys
                .FirstOrDefaultAsync(x => x.Id == id);

            if (result == null)
            {
                return null;
            }

            _context.Librarys.Remove(result);
            await _context.SaveChangesAsync();

            return result;
        }
    }
}