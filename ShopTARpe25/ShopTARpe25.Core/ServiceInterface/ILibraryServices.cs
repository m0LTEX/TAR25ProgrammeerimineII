using ShopTARpe25.Core.Domain;

namespace ShopTARpe25.Core.ServiceInterface
{
    public interface ILibraryServices
    {
        Task<Library> Create(Library library);
        Task<Library?> Update(Library library);
        Task<Library?> DetailAsync(Guid id);
        Task<Library?> Delete(Guid id);
    }
}